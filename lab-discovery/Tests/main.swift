import Foundation
var passed = 0
let kindMask = "255.255.255.240"
@MainActor func check(_ id: String, _ condition: @autoclosure () -> Bool) {
    if !condition() { print("FAIL \(id)"); exit(1) }; passed += 1; print("PASS \(id)")
}
func rec(_ ip: String = "172.20.10.1", _ mask: String = "255.255.255.240", _ index: Int = 1, _ kind: Kind = .local, _ bound: Bool = true) -> Record { Record(index: index, ip: ip, mask: mask, kind: kind, bound: bound) }
func context(_ r: Record = rec()) -> Context { if case .success(let c) = resolve([r]) { return c }; fatalError("fixture") }
func err(_ rs: [Record], _ expected: Failure) -> Bool { if case .failure(let e) = resolve(rs) { return e == expected }; return false }
let rows = [("172.20.10.1",28,"172.20.10.0","172.20.10.15",13,"172.20.10.2","172.20.10.14"),("192.168.43.1",24,"192.168.43.0","192.168.43.255",253,"192.168.43.2","192.168.43.254"),("10.4.5.34",27,"10.4.5.32","10.4.5.63",29,"10.4.5.33","10.4.5.62"),("172.20.10.18",28,"172.20.10.16","172.20.10.31",13,"172.20.10.17","172.20.10.30"),("192.168.7.6",30,"192.168.7.4","192.168.7.7",1,"192.168.7.5","192.168.7.5"),("10.5.1.254",24,"10.5.1.0","10.5.1.255",253,"10.5.1.1","10.5.1.253"),("192.168.1.1",29,"192.168.1.0","192.168.1.7",5,"192.168.1.2","192.168.1.6")]
for (i,r) in rows.enumerated() { let mask = UInt32.max << (32-r.1); let c = context(rec(r.0,format(mask))); check(String(format:"N%02d",i+1), format(c.network)==r.2 && format(c.broadcast)==r.3 && c.peers.count==r.4 && c.peers.first.map(format)==r.5 && c.peers.last.map(format)==r.6) }
check("N08",err([rec("10.0.0.1","255.0.255.0")],.invalidMask))
check("N09",err([rec("10.0.0.1","255.255.254.0")],.scopeTooLarge) && err([rec("10.0.0.1","255.255.0.0")],.scopeTooLarge))
check("N10",err([rec("10.0.0.1","255.255.255.254")],.unsupportedSubnet) && err([rec("10.0.0.0")],.unsupportedSubnet) && err([rec("10.0.0.1","255.255.255.255")],.unsupportedSubnet))
check("N11",err([rec("10.0.0.1",kindMask,1,.excluded)],.noLocalContext))
check("N12",err([rec("169.254.1.1")],.unsupportedScope) && err([rec("fe80::1")],.unsupportedScope) && err([rec("8.8.8.1")],.unsupportedScope))
check("N13",(try? resolve([rec(),rec()]).get()) == context())
check("N14",err([rec(),rec("172.20.10.2",kindMask,2)],.ambiguous) && (try? resolve([rec(),rec("172.20.10.2",kindMask,2)],selection:rec()).get())?.peers.contains(parse("172.20.10.2")!) == false)
check("N15",err([rec("172.20.10.1",kindMask,1,.unknown)],.routeUnverified))
check("N16",err([rec("172.20.10.1",kindMask,1,.local,false)],.routeUnverified))
let c = context(); let host = c.peers[0]; let other = c.peers[1]
func machine(_ profile: Profile? = nil, _ ctx: Context = context(), _ permission: Bool = true) -> Machine { var m = Machine(profile:profile); m.start(ctx,now:0,authorized:permission); return m }
func response(_ m: inout Machine, _ ip: UInt32, _ result: ProbeResult = .open, _ now: Int = 1, route: Bool = true) { m.complete(epoch:m.epoch,ip:ip,result:result,route:route,now:now) }
func drain(_ m: inout Machine) -> Bool { for r in m.cancellations { m.closed(r) }; return true }
func finish(_ m: inout Machine, opens: Set<UInt32> = []) { while !m.active.isEmpty { for ip in m.active.sorted() { response(&m,ip,opens.contains(ip) ? .open : .refused) } } }
var m = machine(); check("D01",m.active == Set(c.peers) && m.requests.allSatisfy{$0.port == 9100 && $0.payload.isEmpty})
m = machine(nil,c,false); check("D02",m.active.count==1 && m.state == .checkingPermission && m.requests.count==1)
response(&m,host,.denied); check("D03",m.state == .permissionRequired && m.active.isEmpty && m.handoff(now:2)==nil)
m = machine(nil,c,false); let old = m.epoch; response(&m,host,.denied); m.start(c,now:10,authorized:true); m.complete(epoch:old,ip:host,result:.open,route:true,now:11); check("D04",m.epoch != old && m.candidates.isEmpty && m.active.count==13)
m = machine(); finish(&m,opens:[host]); check("D05",m.state == .candidates && m.handoff(now:2)==nil && m.profile==nil)
m = machine(); finish(&m,opens:[host,other]); check("D06",m.candidates == [host,other] && m.handoff(now:2)==nil)
let saved = Profile(host:host,stableID:"serial-1")
m = machine(saved); response(&m,host); check("D07",!m.verify(epoch:m.epoch,host,stableID:"wrong",now:2) && m.handoff(now:2)==nil)
m = machine(saved); response(&m,host,.refused); response(&m,other); check("D08",m.verify(epoch:m.epoch,other,stableID:"serial-1",now:2) && m.profile?.host==other && drain(&m) && m.handoff(now:2)==other)
m = machine(saved); response(&m,host); _ = m.verify(epoch:m.epoch,host,stableID:"wrong",now:2); check("D09",m.profile==nil && m.handoff(now:2)==nil)
m = machine(Profile(host:parse("192.168.1.2")!,stableID:nil)); check("D10",!m.active.contains(parse("192.168.1.2")!) && m.active.count==13)
m = machine(); response(&m,host,route:false); check("D11",m.state == .routeUnverified && m.candidates.isEmpty && m.active.isEmpty)
m = machine(); finish(&m); let none = m.state == .noCandidate; m = machine(); m.tick(15000); check("D12",none && m.state == .incomplete)
m = machine(); let token = m.epoch; m.cancel(); let terminal = m.terminalCount; m.complete(epoch:token,ip:host,result:.open,route:true,now:2); m.cancel(); check("D13",m.state == .cancelled && m.active.isEmpty && m.terminalCount==terminal && m.candidates.isEmpty)
m = machine(); let stale = m.epoch; m.networkChanged(now:100); m.complete(epoch:stale,ip:host,result:.open,route:true,now:101); check("D14",m.state == .resolving && m.retryAfter==600 && m.candidates.isEmpty)
m = machine(); m.background(); check("D15",m.state == .cancelled && m.profile==nil && m.active.isEmpty)
let large = context(rec("192.168.1.1","255.255.255.0")); m = machine(nil,large); let first=m.epoch; m.start(large,now:1,authorized:true); check("D16",m.epoch==first && m.active.count==16 && m.requests.count==16)
m = machine(Profile(host:host,stableID:nil)); response(&m,host); check("D17",m.handoff(now:1)==nil && m.confirm(epoch:m.epoch,host,paper:true,now:2) && drain(&m) && m.handoff(now:2)==host && m.handoff(now:30002)==nil)
check("D18",["garbage","224.1.2.3","172.20.10.1","192.168.1.2"].allSatisfy{!c.allows($0)})
m = machine(); response(&m,host); check("D19",!m.confirm(epoch:m.epoch,host,paper:false,now:1) && m.confirm(epoch:m.epoch,host,paper:true,now:2) && m.profile?.stableID==nil && drain(&m) && m.handoff(now:2)==host)
m = machine(); finish(&m); let count=m.requests.count; m.tick(60000); check("D20",m.state == .noCandidate && m.requests.count==count)
check("D21",!Machine.bonjourEnabled(documentedService:nil) && !Machine.bonjourEnabled(documentedService:""))
m = Machine(profile:nil); m.printBusy=true; m.start(c,now:0,authorized:true); check("D22",m.state == .deferred && m.requests.isEmpty)
m = machine(); response(&m,host); _=m.confirm(epoch:m.epoch,host,paper:true,now:1); _=drain(&m); let readyBeforeRevoke=m.handoff(now:1)==host; m.permissionRevoked(); check("D23",readyBeforeRevoke && m.state == .permissionRequired && m.handoff(now:2)==nil)
m = machine(nil,large); m.tick(15000); check("D24",m.state == .incomplete && m.active.isEmpty && m.examined==0 && m.total==253)
m = machine(); response(&m,host); _=m.confirm(epoch:m.epoch,host,paper:true,now:1); _=drain(&m); let readyBeforeChange=m.handoff(now:1)==host; m.networkChanged(now:2); check("D25",readyBeforeChange && m.handoff(now:3)==nil && m.state == .resolving)
check("D26",Profile.decode(Data("{}".utf8))==nil && Profile.decode(Data("not-json".utf8))==nil && Profile.decode(Data("{\"schema\":2,\"host\":1}".utf8))==nil && Profile.decode(saved.encode()!)==saved)
print("TOTAL \(passed)/42")
func extraCheck(_ id: String, _ condition: Bool) { if !condition { print("FAIL \(id)"); exit(1) }; print("PASS \(id)") }
m = machine(saved,large); extraCheck("X01 cached outside scope",m.active.count==16)
m = machine(saved); extraCheck("X02 saved first only",m.active==[host] && m.requests[0].deadline==1500)
response(&m,host); extraCheck("X03 scan after cached probe",m.active.count==12)
m.cancel(); let before=m.epoch; m.start(c,now:4,authorized:true); extraCheck("X04 drain barrier",m.epoch==before && m.active.isEmpty)
_ = drain(&m); m.start(c,now:5,authorized:true); extraCheck("X05 resume after close",m.epoch != before && !m.active.isEmpty)
m = machine(nil,c,false); response(&m,host,.timeout); extraCheck("X06 unknown permission",m.state == .permissionUnknown && m.requests.count==1)
m = machine(); response(&m,host); extraCheck("X07 stale candidate",!m.confirm(epoch:m.epoch,host,paper:true,now:30001))
m = machine(); response(&m,host,.open,751); extraCheck("X08 late open not candidate",m.candidates.isEmpty)
let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
let store=ProfileStore(url:dir.appendingPathComponent("profile.json"))
try store.save(saved); extraCheck("X09 file save/load",store.load()==saved)
try store.save(nil); extraCheck("X10 file remove",store.load()==nil)
try FileManager.default.removeItem(at:dir)
m = machine(saved); response(&m,host); let prior=m.epoch; m.networkChanged(now:10); _=drain(&m); m.start(c,now:510,authorized:true); response(&m,host,.open,511); extraCheck("X11 stale identity callback",!m.verify(epoch:prior,host,stableID:"serial-1",now:512) && m.handoff(now:512)==nil)
extraCheck("X12 stale paper confirmation",!m.confirm(epoch:prior,host,paper:true,now:512) && m.profile==saved)
extraCheck("X13 unknown competing interface",err([rec(),rec("10.0.0.1",kindMask,2,.unknown)],.routeUnverified))
let coordinator = DiscoveryCoordinator()
await withTaskGroup(of: Void.self) { group in for _ in 0..<32 { group.addTask { await coordinator.apply { $0.start(large,now:0,authorized:true) } } } }
let snapshot = await coordinator.snapshot()
extraCheck("X14 actor coalesces concurrent starts",snapshot.epoch==1 && snapshot.active.count==16 && snapshot.requests.count==16)
print("EXTRA 14/14")
