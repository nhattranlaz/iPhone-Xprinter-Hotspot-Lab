import Foundation
@main struct IntegrationTests {
 @MainActor static func main() throws {
  var n=0
  func check(_ id:String,_ condition:@autoclosure ()->Bool) { guard condition() else { print("FAIL \(id)"); exit(1) }; n += 1; print("PASS \(id)") }
  let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
  defer { try? FileManager.default.removeItem(at:dir) }
  let store=ProfileStore(url:dir.appendingPathComponent("profile.json"))
  let r=Record(index:7,ip:"172.20.10.1",mask:"255.255.255.252",kind:.local,bound:true)
  let r2=Record(index:8,ip:"192.168.1.1",mask:"255.255.255.252",kind:.local,bound:true)
  var records=[r], now=0, launched:[Request]=[], stops:[Request]=[]
  let d=AdapterDriver(store:store,snapshot:{records},clock:{now},launch:{launched.append($0)},stop:{stops.append($0)})
  d.foreground(true); d.search(authorized:true)
  let q=launched.last!
  check("I01 cannot print during probe",!d.beginTrial(epoch:q.epoch,ip:q.ip))
  d.finished(q,result:.open,route:true)
  check("I02 port alone not ready",d.handoff()==nil && store.load()==nil)
  check("I03 wrong epoch rejected",!d.beginTrial(epoch:q.epoch &+ 1,ip:q.ip))
  check("I04 unobserved IP rejected",!d.beginTrial(epoch:q.epoch,ip:q.ip &+ 1))
  check("I05 explicit trial accepted",d.beginTrial(epoch:q.epoch,ip:q.ip))
  check("I06 duplicate trial rejected",!d.beginTrial(epoch:q.epoch,ip:q.ip))
  check("I07 cannot confirm before physical paper",!d.finishTrial(epoch:q.epoch,ip:q.ip,sent:true,paper:false))
  check("I08 cannot confirm unknown send",!d.finishTrial(epoch:q.epoch,ip:q.ip,sent:false,paper:true))
  let before=launched.count; d.search(authorized:true); d.tick()
  check("I09 no scan while test active",launched.count==before && d.handoff()==nil)
  check("I10 physical proof persists",d.finishTrial(epoch:q.epoch,ip:q.ip,sent:true,paper:true) && store.load()?.host==q.ip && d.handoff()==q.ip)
  check("I11 duplicate proof rejected",!d.finishTrial(epoch:q.epoch,ip:q.ip,sent:true,paper:true))
  d.search(authorized:true); let q2=launched.last!; d.finished(q2,result:.open,route:true)
  check("I12 cached hint not ready",d.handoff()==nil && d.beginTrial(epoch:q2.epoch,ip:q2.ip))
  records=[r2]; d.tick(); check("I13 route drift blocks confirmation",!d.finishTrial(epoch:q2.epoch,ip:q2.ip,sent:true,paper:true) && d.handoff()==nil)
  now+=500; d.search(authorized:true); let q3=launched.last!
  check("I14 new scope after explicit completed trial",q3.index==8 && q3.epoch != q2.epoch)
  d.finished(q3,result:.open,route:true); now+=30000
  check("I15 expired candidate rejected",!d.beginTrial(epoch:q3.epoch,ip:q3.ip))
  d.search(authorized:true); let q4=launched.last!; d.finished(q4,result:.open,route:true)
  check("I16 foreground trial",d.beginTrial(epoch:q4.epoch,ip:q4.ip))
  d.foreground(false); d.foreground(true)
  check("I17 background invalidates confirmation",!d.finishTrial(epoch:q4.epoch,ip:q4.ip,sent:true,paper:true) && d.handoff()==nil)
  check("I18 old persisted hint unchanged",store.load()?.host==q.ip)
  let large=Record(index:9,ip:"10.1.1.1",mask:"255.255.255.240",kind:.local,bound:true)
  records=[large]; now+=500; let oldCount=launched.count
  check("I19 manual outside scope rejected",!d.search(authorized:true,manualIP:"192.168.1.2") && launched.count==oldCount)
  check("I20 manual valid starts only target",d.search(authorized:true,manualIP:"10.1.1.9"))
  let manual=launched.last!; check("I21 target only",manual.ip==parse("10.1.1.9")! && launched.count==oldCount+1 && d.machine.total==1)
  d.finished(manual,result:.open,route:true)
  check("I22 manual remains candidate",d.machine.candidates==[manual.ip] && d.handoff()==nil && launched.count==oldCount+1)
  print("TOTAL \(n)/22")
 }
}
