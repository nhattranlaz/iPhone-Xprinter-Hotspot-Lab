import Foundation
final class FirstJoinChannel: TouchChannel {
    var opens = 0, sends = 0, closes = 0
    var lastError: Int32?
    var denySend = false
    func open(host: TouchHost, port: UInt16) -> Bool { opens += 1; return true }
    func broadcast(length: Int, fill: UInt8) -> Bool { sends += 1; lastError = denySend ? EACCES : nil; return !denySend }
    func receive() -> TouchDatagram? { nil }
    func reply(to packet: TouchDatagram) -> Bool { false }
    func close() -> Bool { closes += 1; return true }
}
@main struct FirstJoinPolicyTests {
    static func main() {
        var count = 0
        func check(_ name: String, _ ok: Bool) { guard ok else { print("FAIL \(name)"); exit(1) }; count += 1; print("PASS \(name)") }
        let h = TouchHost(index: 7, ip: 0xac140a01, mask: 0xfffffff0)
        let sha = String(repeating: "a", count: 40)
        func metadata(_ bundle: String = "com.nhattranlaz.xprinterhotspotlab", _ build: String = "5", _ mode: String = "owner-lab-v2", _ source: String = String(repeating: "a", count: 40)) -> Bool {
            ExperimentRelease.validPackage(bundle: bundle, version: "2.0", build: build, mode: mode, source: source)
        }
        check("default compile lock", !ExperimentRelease.enabled && !ExperimentRelease.packageSelected)
        check("exact package metadata", metadata())
        check("wrong bundle blocked", !metadata("wrong"))
        check("wrong build blocked", !metadata("com.nhattranlaz.xprinterhotspotlab", "05"))
        check("wrong mode blocked", !metadata("com.nhattranlaz.xprinterhotspotlab", "5", "locked"))
        check("bad source blocked", !metadata("com.nhattranlaz.xprinterhotspotlab", "5", "owner-lab-v2", String(sha.dropLast())))
        var strict = ExperimentGate(released: true, foreground: true, consent: true, hostConfirmed: true, signed: .verified, permission: .unknown)
        check("strict unknown permission blocked", !strict.allowed)
        strict.permission = .verified; strict.signed = .unknown
        check("strict unknown signing blocked", !strict.allowed)
        var lab = ExperimentGate(released: true, foreground: true, consent: true, hostConfirmed: true, signed: .unknown, permission: .unknown, osControlledFirstJoin: true, approvedPackagePath: true)
        check("scoped OS controlled attempt", lab.allowed)
        check("evidence stays unknown", lab.permission == .unknown && lab.signed == .unknown)
        var bad = lab; bad.approvedPackagePath = false
        check("missing package selection blocks", !bad.allowed)
        bad = lab; bad.osControlledFirstJoin = false
        check("missing explicit policy blocks", !bad.allowed)
        bad = lab; bad.signed = .denied
        check("known bad signing blocks", !bad.allowed)
        bad = lab; bad.permission = .denied
        check("known permission denial blocks", !bad.allowed)
        bad = lab; bad.released = false
        check("release lock blocks", !bad.allowed)
        bad = lab; bad.foreground = false
        check("background blocks", !bad.allowed)
        bad = lab; bad.consent = false
        check("no consent blocks", !bad.allowed)
        bad = lab; bad.hostConfirmed = false
        check("unconfirmed host blocks", !bad.allowed)
        let c = FirstJoinChannel(), s = PasswordExperimentSession(channel: c)
        func start(_ gate: ExperimentGate = lab, _ idle: Bool = true) -> Bool { s.start(password: "testpass", host: h, gate: gate, discoveryIdle: idle, now: 0) }
        var handoffs = 0
        func tick(_ now: Int, _ gate: ExperimentGate = lab) -> TouchRunResult { s.tick(now: now, host: h, gate: gate, discoveryIdle: true, handoff: { _ in handoffs += 1; return true }) }
        check("busy Discovery prevents attempt", !start(lab, false) && c.opens == 0)
        check("first join no peer proof fake channel", start() && c.opens == 1)
        c.denySend = true
        check("OS denial stops without handoff", tick(0) == .transportFailed && c.closes == 1 && handoffs == 0)
        c.denySend = false
        check("explicit fresh attempt", start())
        check("first fake send", tick(0) == .sent)
        lab.permission = .denied
        check("revocation stops", tick(15, lab) == .stopped && c.closes == 2 && handoffs == 0)
        lab.permission = .unknown
        check("explicit restart", start())
        _ = tick(0)
        check("timeout closes before Discovery", tick(90000) == .readyForDiscovery && c.closes == 3 && handoffs == 1)
        check("no second handoff", tick(90001) == .stopped && handoffs == 1)
        print("TOTAL \(count)/27")
    }
}
