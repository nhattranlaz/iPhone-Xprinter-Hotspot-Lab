import Foundation

final class TestUDP29: HostUDP {
    var opens = 0, closes = 0, sends = 0, replies = 0
    var openFailure: HostFailure?, sendFailure: HostFailure?, closeFailure: HostFailure?
    var packets: [HostPacket] = []
    func open(route: HostRoute, port: UInt16) throws { opens += 1; if let e = openFailure { throw e } }
    func broadcast(length: Int, fill: UInt8, port: UInt16) throws { if let e = sendFailure { throw e }; sends += 1 }
    func receive() throws -> HostPacket? { packets.isEmpty ? nil : packets.removeFirst() }
    func reply(_ bytes: [UInt8], to packet: HostPacket) throws { replies += 1 }
    func close() throws { closes += 1; if let e = closeFailure { throw e } }
}
final class TestPulse29: HostPulseToken {
    let step: @MainActor () -> Bool
    private(set) var cancelled = false
    init(_ step: @escaping @MainActor () -> Bool) { self.step = step }
    func cancel() { cancelled = true }
    @MainActor func fire() -> Bool { step() } // deliberately allow stale callback testing
}
@MainActor final class Fixture29 {
    let udp = TestUDP29()
    var snapshot: HostInventory = .rows([])
    var now: Int64 = 0
    var pulses: [TestPulse29] = []
    func owner() -> HostRouteOwner {
        HostRouteOwner(udp: udp, inventory: { [weak self] in self?.snapshot ?? .rows([]) }, clock: { [weak self] in self?.now ?? 0 }, schedule: { [weak self] step in
            let p = TestPulse29(step); self?.pulses.append(p); return p
        })
    }
}
@main struct HostRouteOwnerTests {
    @MainActor static func main() throws {
        var n = 0
        func check(_ label: String, _ pass: Bool) { guard pass else { print("FAIL \(label)"); exit(1) }; n += 1; print("PASS \(label)") }
        let route = HostRoute(index: 7, address: 0xac140a01, mask: 0xffff0000)
        let other = HostRoute(index: 8, address: 0xc0a80101, mask: 0xffffff00)
        let changed = HostRoute(index: 7, address: 0xac140a02, mask: route.mask)
        func row(_ r: HostRoute, _ name: String = "test", up: Bool = true, broadcast: Bool = true, excluded: Bool = false) -> HostInterfaceRow {
            HostInterfaceRow(route: r, name: name, up: up, broadcast: broadcast, excluded: excluded)
        }
        func resolve(_ rows: [HostInterfaceRow], _ target: HostRoute?) -> HostResolution { HostRouteResolver.resolve(.rows(rows), verifiedTarget: target) }
        func make(_ mark: Int) throws -> WirePlan { try WireEncoder.make(.v2, ssid:"LabSSID",password:"testpass",identity:.omittedV2Candidate,portMark:mark,padding:{0}) }
        check("inventory error preserved", HostRouteResolver.resolve(.unavailable(13),verifiedTarget:route) == .unavailable(13))
        check("empty inventory distinct", resolve([],route) == .noIPv4)
        check("single interface not AP proof", resolve([row(route)],nil) == .targetUnknown)
        check("name not AP proof", resolve([row(route,"bridge100")],nil) == .targetUnknown)
        check("multiple interfaces not guessed", resolve([row(route),row(other)],nil) == .targetUnknown)
        check("exact target selected among others", resolve([row(route),row(other)],route) == .selected(route))
        check("no arbitrary subnet size restriction", resolve([row(route)],route) == .selected(route))
        check("changed address rejected", resolve([row(changed)],route) == .targetAbsent)
        check("target absent no fallback", resolve([row(other)],route) == .targetAbsent)
        check("down interface rejected", resolve([row(route,up:false)],route) == .targetAbsent)
        check("nonbroadcast rejected", resolve([row(route,broadcast:false)],route) == .targetAbsent)
        check("excluded interface rejected", resolve([row(route,excluded:true)],route) == .targetAbsent)
        check("duplicate identical rows accepted", resolve([row(route),row(route)],route) == .selected(route))
        let f = Fixture29(); f.snapshot = .rows([row(route),row(other)]); let o = f.owner()
        check("no I/O on initialization", f.udp.opens == 0 && f.pulses.isEmpty)
        check("background start rejected", o.start(version:.v2,verifiedTarget:route,makePlan:make).status == .cancelled && f.udp.opens == 0)
        o.setForeground(true)
        check("unknown target no socket", o.start(version:.v2,verifiedTarget:nil,makePlan:make).status == .failed(.route) && o.resolution == .targetUnknown && f.udp.opens == 0)
        check("explicit start creates one pulse", o.start(version:.v2,verifiedTarget:route,makePlan:make).status == .waiting && f.udp.opens == 1 && f.pulses.count == 1)
        let first = f.pulses[0]
        check("duplicate start preserves live session", o.start(version:.v2,verifiedTarget:route,makePlan:make).status == .failed(.busy) && o.active && !first.cancelled)
        f.now=299; check("timer honors initial delay", first.fire() && f.udp.sends == 0)
        f.now=300; check("timer sends one packet", first.fire() && f.udp.sends == 1)
        f.now=301; check("timer does not oversend", first.fire() && f.udp.sends == 1)
        o.setForeground(false)
        check("background closes socket and pulse", !o.active && first.cancelled && f.udp.closes == 1 && o.update.status == .cancelled)
        check("stale callback cannot send", !first.fire() && f.udp.sends == 1)
        o.setForeground(true)
        check("foreground does not auto restart", !o.active && f.udp.opens == 1)
        check("new start needs fresh target", o.start(version:.v2,verifiedTarget:nil,makePlan:make).status == .failed(.route))
        _ = o.start(version:.v2,verifiedTarget:route,makePlan:make)
        let second=f.pulses[1]; f.now=601
        check("old generation cannot drive new session", !first.fire() && f.udp.sends == 1)
        check("new generation drives current session", second.fire() && f.udp.sends == 2)
        f.snapshot = .rows([row(changed)]); f.now=602
        check("route drift stops immediately", !second.fire() && o.update.status == .failed(.route) && o.resolution == .targetAbsent && f.udp.closes == 2)
        f.snapshot = .rows([row(route)]); _ = o.start(version:.v2,verifiedTarget:route,makePlan:make)
        let third=f.pulses[2]; f.now=902; _=third.fire()
        f.udp.packets=[HostPacket(bytes:[1,2,1,2,3,4,5],source:0xac140a02,port:7002)]
        f.now=903; check("ACK stops pulse and closes", !third.fire() && third.cancelled && o.update.status == .acknowledged && f.udp.replies == 2 && f.udp.closes == 3)
        check("terminal cancel idempotent", o.cancel().status == .acknowledged && f.udp.closes == 3)
        _ = o.start(version:.v2,verifiedTarget:route,makePlan:make); let fourth=f.pulses[3]
        f.now=1203; _=fourth.fire(); f.now=91203
        check("timeout terminates without confirmed join", !fourth.fire() && o.update.status == .timeout && o.update.response == nil && fourth.cancelled)
        _ = o.start(version:.v2,verifiedTarget:route,makePlan:make); let fifth=f.pulses[4]; f.snapshot = .unavailable(5); f.now+=1
        check("inventory failure closes and exposes errno", !fifth.fire() && o.resolution == .unavailable(5) && o.update.status == .failed(.route))
        let g=Fixture29(); g.snapshot = .rows([row(route)]); g.udp.openFailure = .os("bind",13); let p=g.owner(); p.setForeground(true)
        check("open failure no pulse or retry", p.start(version:.v2,verifiedTarget:route,makePlan:make).status == .failed(.os("bind",13)) && g.pulses.isEmpty && g.udp.opens == 1)
        g.udp.openFailure=nil; _=p.start(version:.v2,verifiedTarget:route,makePlan:make); g.udp.sendFailure = .os("sendto",51); g.now=300
        check("send failure stops pulse", !g.pulses[0].fire() && p.update.status == .failed(.os("sendto",51)) && g.pulses[0].cancelled)
        let h=Fixture29(); h.snapshot = .rows([row(route)]); var q: HostRouteOwner?=h.owner(); q?.setForeground(true); _=q?.start(version:.v2,verifiedTarget:route,makePlan:make)
        weak var weakOwner=q; q=nil
        check("owner teardown closes socket", weakOwner == nil && h.udp.closes == 1 && h.pulses[0].cancelled)
        check("teardown callback inert", !h.pulses[0].fire() && h.udp.sends == 0)
        let j=Fixture29(); j.snapshot = .rows([row(route)]); let k=j.owner(); k.setForeground(true); _=k.start(version:.v2,verifiedTarget:route,makePlan:make); j.udp.closeFailure = .close
        check("close failure quarantines", k.cancel().status == .failed(.close) && j.pulses[0].cancelled)
        check("quarantine refuses reopening", k.start(version:.v2,verifiedTarget:route,makePlan:make).status == .failed(.busy) && j.udp.opens==1)
        print("TOTAL \(n)/\(n)")
    }
}
