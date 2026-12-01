import Foundation

// Independent transport contract. A route must come from current host evidence,
// not a cached/fabricated address. No Discovery, socket preflight or scan.
struct HostRoute: Equatable {
    let index: UInt32
    let address: UInt32 // host byte order
    let mask: UInt32
    var bytes: [UInt8] { [24,16,8,0].map { UInt8(truncatingIfNeeded: address >> $0) } }
    var valid: Bool {
        let inverse = ~mask
        return index > 0 && address != 0 && address != UInt32.max && mask != 0 && inverse & (inverse &+ 1) == 0
    }
    func peer(_ ip: UInt32) -> Bool {
        valid && ip != 0 && ip != address && ip != UInt32.max && (ip & mask) == (address & mask) && ip != (address & mask) && ip != (address | ~mask)
    }
}
struct HostPacket {
    let bytes: [UInt8]
    let source: UInt32
    let port: UInt16
    var sourceBytes: [UInt8] { [24,16,8,0].map { UInt8(truncatingIfNeeded: source >> $0) } }
}
enum HostFailure: Error, Equatable {
    case route, plan, busy, clock, portInUse, os(String, Int32), close
}
protocol HostUDP: AnyObject {
    // open must verify the selected current interface and bind to it; no default route fallback.
    // On failure, no socket may remain owned unless close() reports failure.
    func open(route: HostRoute, port: UInt16) throws
    func broadcast(length: Int, fill: UInt8, port: UInt16) throws
    func receive() throws -> HostPacket?
    func reply(_ bytes: [UInt8], to packet: HostPacket) throws
    func close() throws
}
enum HostStatus: Equatable {
    case idle, sending, waiting, acknowledged, timeout, cancelled, failed(HostFailure)
}
struct HostUpdate {
    let status: HostStatus
    let response: WireResponse?
    let sentCount: Int
}
// Serialized by caller (e.g. main actor). Caller supplies monotonic ms and fresh
// target route evidence. Poll never sleeps, never emits catch-up bursts.
final class HostSession {
    private let udp: HostUDP
    private var route: HostRoute?
    private var plan: WirePlan?
    private var owns = false, quarantined = false
    private var last: Int64 = 0, due: Int64 = 0, first: Int64?
    private var cursor = 0, guideCursor = 0, interval = 15
    private var ack = WireACK()
    private(set) var status: HostStatus = .idle
    private(set) var sentCount = 0
    private(set) var response: WireResponse?
    init(udp: HostUDP) { self.udp = udp }
    var active: Bool { owns && !quarantined }
    private func view() -> HostUpdate { HostUpdate(status: status, response: response, sentCount: sentCount) }
    private func fail(_ error: Error) -> HostFailure { error as? HostFailure ?? .os("unexpected", -1) }
    private func end(_ final: HostStatus) -> HostUpdate {
        if owns {
            do { try udp.close(); owns = false }
            catch { quarantined = true; status = .failed(.close); plan = nil; route = nil; return view() }
        }
        status = final; plan = nil; route = nil; return view()
    }
    // Rebuild plan for each V2 listen-port mark BEFORE any packet is sent.
    // The only port fallback is EADDRINUSE; other failures stop immediately.
    func start(version: WireVersion, route selected: HostRoute, now: Int64,
               makePlan: (Int) throws -> WirePlan) -> HostUpdate {
        guard !owns, !quarantined else { return HostUpdate(status: .failed(.busy), response: nil, sentCount: sentCount) }
        response = nil; sentCount = 0; ack = WireACK(); first = nil; cursor = 0; guideCursor = 0; interval = 15
        guard now >= 0, now <= Int64.max - 100_000 else { status = .failed(.clock); return view() }
        guard selected.valid else { status = .failed(.route); return view() }
        for mark in 0...(version == .v2 ? 3 : 0) {
            let p: WirePlan
            do { p = try makePlan(mark) } catch { status = .failed(.plan); return view() }
            let ports = [18266,28266,38266,48266]
            guard p.version == version, p.listenPort == ports[mark], !p.lengths.isEmpty,
                  p.lengths.allSatisfy({ $0 > 0 && $0 <= 1200 }),
                  version == .v2 || (p.guide == [515,514,513,512] && Array(p.header.suffix(4)) == selected.bytes) else {
                status = .failed(.plan); return view()
            }
            do { try udp.open(route: selected, port: UInt16(p.listenPort)) }
            catch {
                let error = fail(error)
                // Adapter close is idempotent after clean open failure; quarantine uncertain cleanup.
                do { try udp.close() } catch { quarantined = true; status = .failed(.close); return view() }
                if error == .portInUse && version == .v2 && mark < 3 { continue }
                status = .failed(error); return view()
            }
            owns = true; route = selected; plan = p; last = now
            due = now + Int64(version == .v2 ? WireTiming.v2InitialDelay : 0)
            status = .waiting; return view()
        }
        status = .failed(.portInUse); return view()
    }
    func poll(now: Int64, currentRoute: HostRoute?) -> HostUpdate {
        guard active, let p = plan, let r = route else { return view() }
        guard now >= last, now <= Int64.max - 100_000 else { return end(.failed(.clock)) }
        last = now
        guard currentRoute == r else { return end(.failed(.route)) }
        let elapsed = first.map { now - $0 } ?? 0
        let timeout: Int64 = p.version == .v2 ? Int64(WireTiming.v2Timeout) : 60_000
        if first != nil && elapsed >= timeout { return end(.timeout) }
        do {
            // Bounded receive work. Ignore pre-send/stale/nonlocal data; no ACK => no confirmed join.
            for _ in 0..<8 {
                guard let packet = try udp.receive() else { break }
                guard packet.port != 0, let a = ack.parse(packet.bytes, source: packet.sourceBytes, plan: p, active: true, sent: sentCount > 0, localPeer: r.peer(packet.source)) else { continue }
                if a.isNew && response == nil { response = a }
                for _ in 0..<a.replyCount { try udp.reply(a.replyPayload, to: packet) }
            }
            if response != nil { return end(.acknowledged) } // one target; ACK is only a candidate
            guard now >= due else { return view() }
            if p.version == .v1 && first != nil && elapsed >= 45_000 { status = .waiting; return view() }
            let length: Int
            if p.version == .v2 { length = p.lengths[cursor] }
            else if WireTiming.v1Phase(Int(elapsed)) == "guide" {
                length = p.guide[guideCursor]; guideCursor = (guideCursor + 1) % p.guide.count
            } else { length = p.lengths[cursor] }
            try udp.broadcast(length: length, fill: p.fill, port: UInt16(p.destinationPort))
            if first == nil { first = now }
            sentCount += 1; status = .sending
            if p.version == .v2 {
                cursor = (cursor + 1) % p.lengths.count
                let old = interval
                interval = WireTiming.v2NextInterval(previous: old, cycleFinished: cursor == 0, elapsed: Int(elapsed))
                due = now + Int64(WireTiming.v2Gap(packetInterval: old, cycleFinished: cursor == 0, nextInterval: interval))
            } else {
                if WireTiming.v1Phase(Int(elapsed)) == "data" { cursor = (cursor + 1) % p.lengths.count }
                due = now + Int64(WireTiming.v1Interval)
            }
            return view()
        } catch { return end(.failed(fail(error))) }
    }
    func cancel() -> HostUpdate { active ? end(.cancelled) : view() }
}
