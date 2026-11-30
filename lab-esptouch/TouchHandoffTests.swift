import Foundation
@main struct HandoffTests {
 static func main() {
  var n=0
  func check(_ name:String,_ ok:Bool){if !ok{print("FAIL \(name)");exit(1)};n+=1;print("PASS \(name)")}
  let row=Row(index:7,ip:0xac140a01,mask:0xfffffff0,kind:.local,up:true,broadcast:true)
  let h=TouchHost(index:7,ip:row.ip,mask:row.mask)
  let good=Approval(foreground:true,consent:true,hostConfirmed:true,permission:.verified,signed:.verified)
  check("Preflight context",touchHost(row,approval:good,inventory:[row])==h)
  var gate=good;gate.signed = .unknown
  check("signed evidence unknown",touchHost(row,approval:gate,inventory:[row])==nil)
  gate=good;gate.permission = .unknown
  check("permission unknown",touchHost(row,approval:gate,inventory:[row])==nil)
  check("stale row",touchHost(row,approval:good,inventory:[])==nil)
  let r=Record(index:7,ip:"172.20.10.1",mask:"255.255.255.240",kind:.local,bound:true)
  check("Discovery context exact",touchDiscovery(h,records:[r],transportClosed:true,authorized:true)?.peers.count==13)
  check("socket still open",touchDiscovery(h,records:[r],transportClosed:false,authorized:true)==nil)
  check("no consent",touchDiscovery(h,records:[r],transportClosed:true,authorized:false)==nil)
  let drift=Record(index:7,ip:r.ip,mask:"255.255.255.0",kind:.local,bound:true)
  check("changed subnet",touchDiscovery(h,records:[drift],transportClosed:true,authorized:true)==nil)
  let unbound=Record(index:7,ip:r.ip,mask:r.mask,kind:.local,bound:false)
  check("unbound route",touchDiscovery(h,records:[unbound],transportClosed:true,authorized:true)==nil)
  print("TOTAL \(n)/9")
 }
}
