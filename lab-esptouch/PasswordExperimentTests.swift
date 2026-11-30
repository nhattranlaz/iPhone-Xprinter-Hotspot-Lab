import Foundation

final class ExperimentMemoryChannel: TouchChannel {
    var opens = 0, sends = 0, closes = 0, replies = 0
    var closeOK = true, sendOK = true, openOK = true
    var pending: TouchDatagram?
    func open(host: TouchHost, port: UInt16) -> Bool { opens += 1; return openOK }
    func broadcast(length: Int, fill: UInt8) -> Bool { sends += 1; return fill == 0 && sendOK }
    func receive() -> TouchDatagram? { defer { pending = nil }; return pending }
    func reply(to: TouchDatagram) -> Bool { replies += 1; return true }
    func close() -> Bool { closes += 1; return closeOK }
}
@main struct ExperimentTests {
    static func main() throws {
        var n = 0
        func check(_ label: String, _ ok: Bool) { guard ok else { print("FAIL \(label)"); exit(1) }; n += 1; print("PASS \(label)") }
        let host = TouchHost(index: 7, ip: 0xac140a01, mask: 0xfffffff0)
        let other = TouchHost(index: 8, ip: host.ip, mask: host.mask)
        let p = try PasswordExperiment.prepare(password: "testpass", host: host)
        let q = try PasswordExperiment.prepare(password: "fixture12345", host: host, portMark: 2)
        check("release disabled", !ExperimentRelease.enabled)
        check("reference short vector", p.plan.data == [1048,1074,1048,1074,66,193,320,464,576,704,833,960,128,128,128,89,200,372,448,622,767,895,987,129,129,129,112,240,320,448,624,752,880,1017])
        check("reference aligned vector", q.plan.data == [1048,1074,1048,1074,67,192,336,464,579,704,833,961,128,128,128,82,225,358,472,591,767,895,987,129,129,129,117,204,355,448,607,767,864,963])
        check("port mark", q.plan.listenPort == 38266)
        check("host bound", p.host == host)
        func reject(_ password: String) -> Bool { (try? PasswordExperiment.prepare(password: password, host: host)) == nil }
        check("short blocked", reject("fixture"))
        check("64 bytes blocked", reject(String(repeating: "x", count: 64)))
        check("non ASCII blocked", reject("testpassé"))
        check("control byte blocked", reject("testpass\n"))
        check("invalid port blocked", (try? PasswordExperiment.prepare(password: "testpass", host: host, portMark: 4)) == nil)
        check("invalid host blocked", (try? PasswordExperiment.prepare(password: "testpass", host: TouchHost(index: 0, ip: host.ip, mask: host.mask))) == nil)
        let max = try PasswordExperiment.prepare(password: String(repeating: "x", count: 63), host: host)
        check("max ASCII length bounded", max.plan.data.count == 133 && max.plan.data.allSatisfy { (1...1200).contains($0) })
        check("strict encoder unchanged", (try? TouchEncoder.make(.v2, TouchInput(ssid: "", password: "testpass", bssid: [0,0,0,0,0,0]), host: host, omitSSID: true)) == nil)
        let c = ExperimentMemoryChannel(), s = PasswordExperimentSession(channel: c)
        let good = ExperimentGate(released: true, foreground: true, consent: true, hostConfirmed: true, signed: .verified, permission: .verified)
        func start(_ gate: ExperimentGate = good, _ idle: Bool = true) -> Bool { s.start(password: "testpass", host: host, gate: gate, discoveryIdle: idle, now: 0) }
        var gate = good; gate.released = ExperimentRelease.enabled
        check("release lock no open", !start(gate) && c.opens == 0)
        gate = good; gate.signed = .unknown
        check("unknown signing no open", !start(gate) && c.opens == 0)
        gate = good; gate.permission = .unknown
        check("unknown permission no open", !start(gate) && c.opens == 0)
        gate = good; gate.foreground = false
        check("background no open", !start(gate) && c.opens == 0)
        gate = good; gate.consent = false
        check("no consent no open", !start(gate) && c.opens == 0)
        gate = good; gate.hostConfirmed = false
        check("host unconfirmed no open", !start(gate) && c.opens == 0)
        check("Discovery busy no open", !start(good, false) && c.opens == 0)
        check("simulation start", start() && s.blocksDiscovery)
        check("duplicate blocked", !start() && c.opens == 1)
        var handoffs = 0
        func tick(_ time: Int, _ h: TouchHost? = host, _ gate: ExperimentGate = good, _ idle: Bool = true) -> TouchRunResult {
            s.tick(now: time, host: h, gate: gate, discoveryIdle: idle, handoff: { _ in handoffs += 1; return c.closes > 0 })
        }
        check("first send fake", tick(0) == .sent && c.sends == 1)
        check("rate limiting", tick(1) == .waiting && c.sends == 1)
        check("timeout closes and scans once", tick(90000) == .readyForDiscovery && !s.blocksDiscovery && c.closes == 1 && handoffs == 1)
        check("no duplicate scan", tick(90001) == .stopped && handoffs == 1)
        check("restart", start())
        _ = tick(0)
        c.pending = TouchDatagram(bytes: [1,2,1,2,3,4,5], source: 0xac140a02, port: 7002)
        check("ACK closes before handoff", tick(1) == .readyForDiscovery && c.replies == 1 && c.closes == 2 && handoffs == 2)
        check("restart for drift", start())
        check("route change stops", tick(0, other) == .stopped && !s.blocksDiscovery && handoffs == 2)
        check("restart for cancel", start())
        check("cancel closes", s.cancel() == .stopped && !s.blocksDiscovery)
        check("restart for failure", start())
        c.closeOK = false
        check("close failure locks Discovery", tick(90000) == .transportFailed && s.blocksDiscovery && handoffs == 2)
        check("no retry after failed close", !start())
        print("TOTAL \(n)/35")
    }
}
