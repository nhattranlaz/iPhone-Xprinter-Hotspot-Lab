import Foundation
@main struct Tests {
 @MainActor static func main() throws {
  var count = 0
  func check(_ name: String, _ value: @autoclosure () -> Bool) { guard value() else { print("FAIL \(name)"); exit(1) }; count += 1; print("PASS \(name)") }
  let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
  defer { try? FileManager.default.removeItem(at:dir) }
  let store=ProfileStore(url:dir.appendingPathComponent("profile.json"))
  let r=Record(index:7,ip:"172.20.10.1",mask:"255.255.255.240",kind:.local,bound:true)
  let c=try resolve([r]).get()
  var records=[r], now=0
  var launched:[Request]=[], cancelled:[Request]=[]
  let d=AdapterDriver(store:store, snapshot:{records}, clock:{now}, launch:{launched.append($0)}, stop:{cancelled.append($0)})
  d.foreground(true); d.search(authorized:false)
  check("A01 no consent no traffic",launched.isEmpty)
  d.search(authorized:true); check("A02 single permission gate",launched.count==1 && d.state == .checkingPermission)
  let first=launched[0]; check("A03 bound request no payload",first.index==7 && first.source==c.source && first.payload.isEmpty && first.port==9100)
  d.finished(first,result:.open,route:true); check("A04 fanout after closed proof",launched.count==13 && d.state == .searching)
  d.finished(first,result:.open,route:true); check("A05 duplicate close ignored",d.machine.examined==1 && launched.count==13)
  check("A06 no identity from TCP",d.handoff()==nil && store.load()==nil)
  check("A07 explicit confirmation",d.confirm(epoch:d.machine.epoch,ip:first.ip,paper:true) && store.load()?.host==first.ip)
  check("A08 wait for cancellations",cancelled.count==12 && d.handoff()==nil)
  for q in cancelled { d.finished(q,result:.timeout,route:false) }
  check("A09 closed barrier released",d.handoff()==first.ip)
  now=30001; check("A10 lease expiry",d.handoff()==nil)
  now=31000; d.pathChanged(); d.tick(); check("A11 debounce",launched.count==13)
  now+=500; d.tick(); check("A12 cached endpoint prioritized",launched.count==14 && launched.last?.ip==first.ip)
  let cached=launched.last!; d.finished(cached,result:.denied,route:false); check("A13 permission denied",d.state == .permissionRequired && d.handoff()==nil)
  d.foreground(false); d.pathChanged(); now+=1000; d.tick(); check("A14 background no probe",launched.count==14)
  d.foreground(true); d.search(authorized:true); let stale=launched.last!; d.pathChanged(); check("A15 path change cancels",cancelled.contains(stale)); now+=500; d.tick(); check("A16 no new until closed",launched.count==15)
  records=[Record(index:8,ip:"192.168.1.1",mask:"255.255.255.240",kind:.local,bound:true)]; d.finished(stale,result:.open,route:true); d.tick(); check("A17 changed scope requires consent",launched.count==15 && d.handoff()==nil)
  d.search(authorized:true); now+=500; d.tick(); let latest=launched.last!; check("A18 explicit new scope",latest.index==8 && latest.source != first.source)
  now+=30000; d.tick(); check("A19 deadline cancels",cancelled.contains(latest)); d.finished(latest,result:.timeout,route:false); check("A20 unknown not denied",d.state == .permissionUnknown)
  d.setPrintBusy(true); let n=launched.count; d.search(authorized:true); check("A21 print busy",launched.count==n); d.setPrintBusy(false)
  d.search(authorized:true); let q=launched.last!; d.finished(q,result:.open,route:false); check("A22 route mismatch",d.state == .routeUnverified && d.handoff()==nil)
  d.search(authorized:true); let q2=launched.last!; d.finished(q2,result:.open,route:true); let ep=d.machine.epoch; records=[]; check("A23 recheck before confirm",!d.confirm(epoch:ep,ip:q2.ip,paper:true))
  check("A24 no print API",launched.allSatisfy{$0.payload.isEmpty})
  // Separate driver: a silent first host must not block discovery of all peers.
  records=[r]; now=0; launched=[]; cancelled=[]
  let e=AdapterDriver(store:store, snapshot:{records}, clock:{now}, launch:{launched.append($0)}, stop:{cancelled.append($0)})
  e.foreground(true); e.search(authorized:true); let gate=launched[0]
  now=gate.deadline; e.finished(gate,result:.timeout,route:false)
  check("A25 silent first host advances one gate",launched.count==2 && e.state == .checkingPermission && launched[1].ip != gate.ip)
  e.finished(launched[1],result:.denied,route:false); let deniedCount=launched.count
  e.pathChanged(); now+=500; e.tick()
  check("A26 denied stops automatic retry",launched.count==deniedCount && e.handoff()==nil)
  e.search(authorized:true); let current=launched.last!; records=[]; e.tick()
  check("A27 snapshot drift cancels immediately",cancelled.contains(current) && e.handoff()==nil)
  print("TOTAL \(count)/27")
 }
}
