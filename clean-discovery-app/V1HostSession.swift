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
    func open(route: HostRoute, port: UInt16) throws
    func transmit(length: Int, destination: UInt32) throws
    func receive() throws -> HostPacket?
    func close() throws
}
enum HostStatus: Equatable {
    case idle, sending, waiting, acknowledged, timeout, cancelled, failed(HostFailure)
}
struct WireResponse { let source: [UInt8] }
struct HostUpdate {
    let status: HostStatus
    let response: WireResponse?
    let sentCount: Int
}
final class HostSession {
    private let udp: HostUDP
    private var route: HostRoute?, plan: V1Plan?
    private var owns=false, quarantined=false
    private var schedule=V1Schedule()
    private var status:HostStatus = .idle
    private var sentCount=0
    private var response:WireResponse?
    init(udp:HostUDP) { self.udp=udp }
    var active:Bool { owns && !quarantined }
    private func view()->HostUpdate { HostUpdate(status:status,response:response,sentCount:sentCount) }
    private func fail(_ error:Error)->HostFailure { error as? HostFailure ?? .os("unexpected",-1) }
    private func end(_ final:HostStatus)->HostUpdate {
        if owns {
            do { try udp.close(); owns=false }
            catch { quarantined=true; status = .failed(.close); plan=nil; route=nil; return view() }
        }
        status=final; plan=nil; route=nil; return view()
    }
    func start(route selected:HostRoute, now:Int64, plan value:V1Plan)->HostUpdate {
        guard !owns,!quarantined else { return HostUpdate(status:.failed(.busy),response:nil,sentCount:sentCount) }
        sentCount=0; response=nil; schedule=V1Schedule()
        guard selected.valid, value.sender==selected.address else { status = .failed(.route); return view() }
        guard now>=0, now<=Int64.max-60001 else { status = .failed(.clock); return view() }
        do { try udp.open(route:selected,port:18266) }
        catch {
            let failure=fail(error)
            do { try udp.close() } catch { quarantined=true; status = .failed(.close); return view() }
            status = .failed(failure); return view()
        }
        owns=true; route=selected; plan=value; status = .waiting; return view()
    }
    func poll(now:Int64,currentRoute:HostRoute?)->HostUpdate {
        guard active, let plan, let route else { return view() }
        guard currentRoute==route else { return end(.failed(.route)) }
        do {
            let step=schedule.next(now:now,plan:plan)
            if step == .clockError { return end(.failed(.clock)) }
            if step == .timeout { return end(.timeout) }
            for _ in 0..<8 {
                guard let packet=try udp.receive() else { break }
                if sentCount>0, packet.port != 0, route.peer(packet.source),
                   V1Wire.ack(packet.bytes,source:packet.source,marker:plan.marker) {
                    response=WireResponse(source:packet.sourceBytes)
                    return end(.acknowledged)
                }
            }
            switch step {
            case .send(let frame):
                try udp.transmit(length:frame.length,destination:frame.destination)
                sentCount+=1; status = .sending
            case .wait: break
            default: break
            }
            return view()
        } catch { return end(.failed(fail(error))) }
    }
    func cancel()->HostUpdate { active ? end(.cancelled) : view() }
}
