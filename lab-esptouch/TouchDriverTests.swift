import Foundation
final class FakeChannel:TouchChannel {
 var opened=false,openOK=true,sendOK=true,replyOK=true,closeOK=true,opens=0,sends=0,closes=0,replies=0,received:[TouchDatagram]=[]
 var lastLength=0;var lastFill:UInt8=255
 func open(host:TouchHost,port:UInt16)->Bool {opens+=1;opened=openOK;return openOK}
 func broadcast(length:Int,fill:UInt8)->Bool {sends+=1;lastLength=length;lastFill=fill;return sendOK}
 func receive()->TouchDatagram? {received.isEmpty ? nil : received.removeFirst()}
 func reply(to:TouchDatagram)->Bool {replies+=1;return replyOK}
 func close()->Bool {closes+=1;if closeOK {opened=false};return closeOK}
}
@main struct DriverTests {
 static func main() throws {
  var n=0
  func check(_ name:String,_ ok:Bool){if !ok{print("FAIL \(name)");exit(1)};n+=1;print("PASS \(name)")}
  let h=TouchHost(index:7,ip:0xac140a01,mask:0xfffffff0),mac:[UInt8]=[2,1,2,3,4,5]
  let input=TouchInput(ssid:"Lab",password:"testpass",bssid:mac)
  let v1=try TouchEncoder.make(.v1,input,host:h),v2=try TouchEncoder.make(.v2,input,host:h,padding:{0})
  let f=FakeChannel(),d=TouchDriver(channel:f)
  check("blocked before open",!d.start(host:h,plan:v1,now:0,allowed:false) && f.opens==0)
  check("single start",d.start(host:h,plan:v1,now:0,allowed:true) && !d.start(host:h,plan:v2,now:0,allowed:true))
  check("v1 guide payload",d.tick(now:0,current:h,allowed:true) == .sent && f.lastLength==515 && f.lastFill==49)
  check("rate limit",d.tick(now:1,current:h,allowed:true) == .waiting && f.sends==1)
  check("permission loss closes",d.tick(now:2,current:h,allowed:false) == .stopped && d.closed && f.closes==1)
  check("restart",d.start(host:h,plan:v2,now:0,allowed:true))
  check("v2 first payload",d.tick(now:0,current:h,allowed:true) == .sent && f.lastLength==1048 && f.lastFill==0)
  f.received=[TouchDatagram(bytes:[1]+mac,source:0xac140a11,port:7002),TouchDatagram(bytes:[1]+mac,source:0xac140a02,port:7002)]
  check("valid v2 reply then close",d.tick(now:1,current:h,allowed:true) == .readyForDiscovery && f.replies==1 && d.closed)
  check("restart after ACK",d.start(host:h,plan:v1,now:0,allowed:true))
  _=d.tick(now:0,current:h,allowed:true)
  check("timeout closes before discovery",d.tick(now:60000,current:h,allowed:true) == .readyForDiscovery && d.closed)
  check("new session for send failure",d.start(host:h,plan:v1,now:0,allowed:true));f.sendOK=false
  check("send failure closes",d.tick(now:0,current:h,allowed:true) == .transportFailed && d.closed)
  f.sendOK=true;f.closeOK=false
  check("new session for close failure",d.start(host:h,plan:v2,now:0,allowed:true))
  check("close failure blocks handoff",d.cancel() == .transportFailed && !d.closed && !d.start(host:h,plan:v1,now:0,allowed:true))
  f.closeOK=true
  check("close retry explicit",d.cancel() == .stopped && d.closed)
  f.openOK=false
  check("open failure",!d.start(host:h,plan:v1,now:0,allowed:true) && d.closed)
  print("TOTAL \(n)/16")
 }
}
