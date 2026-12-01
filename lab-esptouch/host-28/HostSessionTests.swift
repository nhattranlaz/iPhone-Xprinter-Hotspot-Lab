import Foundation

final class MemoryUDP: HostUDP {
    var opened: [UInt16] = [], sent: [Int] = [], fills: [UInt8] = [], ports: [UInt16] = []
    var replies: [[UInt8]] = [], packets: [HostPacket] = [], closes = 0
    var openErrors: [HostFailure] = [], sendError: HostFailure?, receiveError: HostFailure?, replyError: HostFailure?, closeError: HostFailure?
    func open(route: HostRoute, port: UInt16) throws { opened.append(port); if !openErrors.isEmpty { throw openErrors.removeFirst() } }
    func broadcast(length: Int, fill: UInt8, port: UInt16) throws { if let e = sendError { throw e }; sent.append(length); fills.append(fill); ports.append(port) }
    func receive() throws -> HostPacket? { if let e = receiveError { throw e }; return packets.isEmpty ? nil : packets.removeFirst() }
    func reply(_ bytes: [UInt8], to packet: HostPacket) throws { if let e = replyError { throw e }; replies.append(bytes) }
    func close() throws { closes += 1; if let e = closeError { throw e } }
}
@main struct HostSessionTests {
    static func main() throws {
        var n = 0
        func check(_ label: String, _ pass: Bool) { guard pass else { print("FAIL \(label)"); exit(1) }; n += 1; print("PASS \(label)") }
        let r = HostRoute(index: 7, address: 0xac140a01, mask: 0xfffffff0), wide = HostRoute(index: 8, address: 0xac140a01, mask: 0xffff0000)
        let bad = HostRoute(index: 0, address: r.address, mask: r.mask)
        let peer = HostPacket(bytes:[1,2,1,2,3,4,5], source:0xac140a02, port:7002)
        let foreign = HostPacket(bytes:peer.bytes, source:0xac150a02, port:7002)
        func make(_ mark: Int) throws -> WirePlan { try WireEncoder.make(.v2,ssid:"LabSSID",password:"PPPPPPPP",identity:.omittedV2Candidate,portMark:mark,padding:{0}) }
        let plan = try make(0)
        func fresh() -> (MemoryUDP,HostSession) { let c=MemoryUDP(); return (c,HostSession(udp:c)) }
        let (c,s)=fresh()
        check("no I/O at construction", c.opened.isEmpty && c.sent.isEmpty)
        check("invalid route rejected", s.start(version:.v2,route:bad,now:0,makePlan:make).status == .failed(.route) && c.opened.isEmpty)
        check("wide subnet accepted without scan", s.start(version:.v2,route:wide,now:0,makePlan:make).status == .waiting)
        check("cancel closes once", s.cancel().status == .cancelled && c.closes == 1)
        check("repeat cancel inert", s.cancel().status == .cancelled && c.closes == 1)
        check("start independent of discovery", s.start(version:.v2,route:r,now:0,makePlan:make).status == .waiting && c.opened.last == 18266)
        check("duplicate start rejected", s.start(version:.v2,route:r,now:0,makePlan:make).status == .failed(.busy) && s.active)
        c.packets=[peer]
        check("pre-send ACK ignored", s.poll(now:299,currentRoute:r).response == nil && c.sent.isEmpty && c.replies.isEmpty)
        check("initial 300ms delay", s.poll(now:300,currentRoute:r).status == .sending && c.sent == [plan.lengths[0]])
        check("15ms gap", s.poll(now:314,currentRoute:r).sentCount == 1)
        check("next packet exact", s.poll(now:315,currentRoute:r).sentCount == 2 && c.sent == Array(plan.lengths.prefix(2)))
        for i in 2..<plan.lengths.count { _=s.poll(now:300+Int64(i)*15,currentRoute:r) }
        check("full sequence matches wire27", c.sent == plan.lengths && c.fills.allSatisfy{$0==0} && c.ports.allSatisfy{$0==7001})
        let endTime = 300+Int64(plan.lengths.count-1)*15
        check("inter-cycle gap", s.poll(now:endTime+29,currentRoute:r).sentCount == plan.lengths.count)
        check("cycle restarts", s.poll(now:endTime+30,currentRoute:r).sentCount == plan.lengths.count+1 && c.sent.last == plan.lengths[0])
        check("delayed poll no catch-up burst", s.poll(now:46000,currentRoute:r).sentCount == plan.lengths.count+2)
        check("mid-cycle remains 15ms", s.poll(now:46015,currentRoute:r).sentCount == plan.lengths.count+3)
        for i in 3..<plan.lengths.count { _=s.poll(now:46015+Int64(i-2)*15,currentRoute:r) }
        let last = 46015+Int64(plan.lengths.count-3)*15
        let count = c.sent.count
        check("cycle changes interval after 45s", s.poll(now:last+114,currentRoute:r).sentCount == count)
        check("slow cycle starts at 115ms", s.poll(now:last+115,currentRoute:r).sentCount == count+1)
        check("100ms slow gap", s.poll(now:last+214,currentRoute:r).sentCount == count+1 && s.poll(now:last+215,currentRoute:r).sentCount == count+2)
        c.packets=[foreign,peer,peer]
        let a=s.poll(now:last+216,currentRoute:r)
        check("ACK candidate and duplicate replies", a.status == .acknowledged && a.response?.source == [172,20,10,2] && c.replies == [[1],[1],[1],[1]])
        check("ACK closes session", !s.active && c.closes == 2)
        check("terminal poll inert", s.poll(now:last+217,currentRoute:r).status == .acknowledged)
        let (d,t)=fresh(); d.openErrors=[.portInUse,.portInUse]
        check("port fallback only address in use", t.start(version:.v2,route:r,now:0,makePlan:make).status == .waiting && d.opened == [18266,28266,38266] && d.closes == 2)
        let fallbackPlan=try make(2)
        _=t.poll(now:300,currentRoute:r)
        check("fallback regenerates port flag sequence", d.sent == [fallbackPlan.lengths[0]])
        for i in 1..<fallbackPlan.lengths.count { _=t.poll(now:300+Int64(i)*15,currentRoute:r) }
        check("fallback full sequence", d.sent == fallbackPlan.lengths)
        check("route change stops", t.poll(now:2000,currentRoute:wide).status == .failed(.route) && !t.active)
        let (e,u)=fresh(); e.openErrors=[.os("bind",13)]
        check("permission failure not retried", u.start(version:.v2,route:r,now:0,makePlan:make).status == .failed(.os("bind",13)) && e.opened.count==1)
        e.openErrors=Array(repeating:.portInUse,count:4)
        check("port exhaustion stops", u.start(version:.v2,route:r,now:0,makePlan:make).status == .failed(.portInUse) && e.opened.count==5)
        let (f,v)=fresh(); _=v.start(version:.v2,route:r,now:0,makePlan:make); f.sendError = .os("sendto",51)
        check("send error closes", v.poll(now:300,currentRoute:r).status == .failed(.os("sendto",51)) && f.closes==1)
        let (g,w)=fresh(); _=w.start(version:.v2,route:r,now:0,makePlan:make); g.receiveError = .os("recvfrom",5)
        check("receive error closes", w.poll(now:300,currentRoute:r).status == .failed(.os("recvfrom",5)) && g.closes==1)
        let (j,x)=fresh(); _=x.start(version:.v2,route:r,now:0,makePlan:make); _=x.poll(now:300,currentRoute:r); j.packets=[peer]; j.replyError = .os("reply",5)
        check("reply failure not acknowledged", x.poll(now:301,currentRoute:r).status == .failed(.os("reply",5)) && j.closes==1)
        let (k,y)=fresh(); _=y.start(version:.v2,route:r,now:0,makePlan:make); k.closeError = .close
        check("close failure quarantined", y.cancel().status == .failed(.close) && !y.active)
        check("quarantined session no reopen", y.start(version:.v2,route:r,now:0,makePlan:make).status == .failed(.busy) && k.opened.count==1)
        let (l,z)=fresh(); _=z.start(version:.v2,route:r,now:0,makePlan:make); _=z.poll(now:300,currentRoute:r)
        check("timeout not confirmed join", z.poll(now:90300,currentRoute:r).status == .timeout && z.response==nil && l.closes==1)
        let (_,clock)=fresh(); _=clock.start(version:.v2,route:r,now:100,makePlan:make)
        check("clock reversal fails", clock.poll(now:99,currentRoute:r).status == .failed(.clock))
        let (_,missing)=fresh(); _=missing.start(version:.v2,route:r,now:0,makePlan:make)
        check("missing current route stops", missing.poll(now:300,currentRoute:nil).status == .failed(.route))
        let (m,v1)=fresh(); func v1Plan(_ mark:Int)throws->WirePlan {try WireEncoder.make(.v1,ssid:"Lab",password:"testpass",identity:.known([2,1,2,3,4,5]),senderIPv4:r.bytes,portMark:mark)}
        check("V1 route source matched", v1.start(version:.v1,route:r,now:0,makePlan:v1Plan).status == .waiting)
        _=v1.poll(now:0,currentRoute:r); _=v1.poll(now:8,currentRoute:r)
        check("V1 guide and fill", m.sent == [515,514] && m.fills == [49,49])
        _=v1.poll(now:2000,currentRoute:r)
        check("V1 data phase", m.sent.last == (try v1Plan(0)).lengths[0])
        check("V1 receive-only phase", v1.poll(now:45000,currentRoute:r).status == .waiting && m.sent.count==3)
        check("V1 timeout", v1.poll(now:60000,currentRoute:r).status == .timeout)
        check("V1 wrong sender fails before open", v1.start(version:.v1,route:HostRoute(index:7,address:0xac140a03,mask:r.mask),now:0,makePlan:v1Plan).status == .failed(.plan) && m.opened.count==1)
        print("TOTAL \(n)/\(n)")
    }
}
