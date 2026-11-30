import Foundation
final class MemoryChannel:TouchChannel {
 var opens=0,sends=0,closes=0,replies=0,closeOK=true,pending:TouchDatagram?
 func open(host:TouchHost,port:UInt16)->Bool {opens+=1;return true}
 func broadcast(length:Int,fill:UInt8)->Bool {sends+=1;return true}
 func receive()->TouchDatagram? {defer{pending=nil};return pending}
 func reply(to:TouchDatagram)->Bool {replies+=1;return true}
 func close()->Bool {closes+=1;return closeOK}
}
@main struct FlowTests {
 static func main() throws {
  var n=0
  func check(_ name:String,_ pass:Bool){guard pass else{print("FAIL \(name)");exit(1)};n+=1;print("PASS \(name)")}
  let h=TouchHost(index:7,ip:0xac140a01,mask:0xfffffff0),other=TouchHost(index:8,ip:0xac140a01,mask:0xfffffff0),mac:[UInt8]=[2,1,2,3,4,5]
  let p=try makeAutoConnectPlan(scan:.none,version:.v2,identity:HostedIdentity(host:h,bssid:mac,ssid:nil),host:h,password:"testpass",padding:{0})
  let c=MemoryChannel(),flow=AutoConnectFlow(driver:TouchDriver(channel:c))
  var handed:[TouchHost]=[]
  func tick(_ time:Int,_ host:TouchHost?=h,_ allowed:Bool=true,_ idle:Bool=true)->TouchRunResult {flow.tick(now:time,current:host,allowed:allowed,discoveryIdle:idle,handoff:{handed.append($0);return true})}
  check("mismatched host never opens",!flow.start(p,current:other,allowed:true,discoveryIdle:true,now:0) && c.opens==0)
  check("permission gate before open",!flow.start(p,current:h,allowed:false,discoveryIdle:true,now:0) && c.opens==0)
  check("busy discovery blocks open",!flow.start(p,current:h,allowed:true,discoveryIdle:false,now:0) && c.opens==0)
  check("verified plan starts",flow.start(p,current:h,allowed:true,discoveryIdle:true,now:0))
  check("no duplicate session",!flow.start(p,current:h,allowed:true,discoveryIdle:true,now:0))
  check("send simulation only",tick(0) == .sent && c.sends==1)
  c.pending=TouchDatagram(bytes:[1]+mac,source:0xac140a02,port:7002)
  check("ACK hands off after close",tick(1) == .readyForDiscovery && c.closes==1 && handed==[h])
  check("handoff once",tick(2) == .stopped && handed.count==1)
  check("timeout run starts",flow.start(p,current:h,allowed:true,discoveryIdle:true,now:0))
  _=tick(0)
  check("timeout hands off for scan",tick(90000) == .readyForDiscovery && handed.count==2)
  check("route change run starts",flow.start(p,current:h,allowed:true,discoveryIdle:true,now:0))
  check("route change cancels no handoff",tick(1,other) == .stopped && handed.count==2)
  check("discovery race run starts",flow.start(p,current:h,allowed:true,discoveryIdle:true,now:0))
  check("busy discovery cancels",tick(1,h,true,false) == .stopped && handed.count==2)
  check("close failure run starts",flow.start(p,current:h,allowed:true,discoveryIdle:true,now:0))
  c.closeOK=false
  check("close failure blocks handoff",tick(90000) == .transportFailed && handed.count==2)
  check("failed close locks subsequent start",!flow.start(p,current:h,allowed:true,discoveryIdle:true,now:0))
  print("TOTAL \(n)/17")
 }
}
