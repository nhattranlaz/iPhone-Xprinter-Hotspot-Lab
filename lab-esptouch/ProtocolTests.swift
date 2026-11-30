import Foundation
@main struct ProtocolTests {
 static func main() throws {
  var count=0
  func check(_ name:String,_ ok:Bool) { if !ok { print("FAIL \(name)"); exit(1) };count+=1; print("PASS \(name)") }
  let mac:[UInt8]=[2,1,2,3,4,5]
  let input=TouchInput(ssid:"Lab",password:"testpass",bssid:mac)
  let host=TouchHost(index:7,ip:0xac140a01,mask:0xfffffff0)
  let v1=try TouchEncoder.make(.v1,input,host:host)
  let v2=try TouchEncoder.make(.v2,input,host:host,portMark:2,padding:{0})
  check("crc Dallas known vector",TouchEncoder.crc(Array("123456789".utf8))==0xa1)
  check("v1 guide",v1.guide == [515,514,513,512])
  check("v1 count",v1.data.count==78)
  check("v1 length marker",v1.marker==20)
  check("v1 reference first triple",Array(v1.data.prefix(3)) == [249,296,156])
  check("v2 count",v2.data.count==45)
  check("v2 synchronization",Array(v2.data.prefix(4)) == [1048,1075,1048,1075])
  check("v2 port",v2.listenPort==38266)
  check("dynamic broadcast",host.destination==0xac140a0f)
  check("bad subnet",TouchHost(index:7,ip:0xac140a01,mask:0xff00ff00).destination==nil)
  func rejects(_ input:TouchInput,_ version:TouchVersion = .v1,_ mark:Int = 0)->Bool { (try? TouchEncoder.make(version,input,host:host,portMark:mark)) == nil }
  check("unknown BSSID blocked",rejects(TouchInput(ssid:"Lab",password:"testpass",bssid:[])))
  check("zero BSSID blocked",rejects(TouchInput(ssid:"Lab",password:"testpass",bssid:Array(repeating:0,count:6))))
  check("multicast BSSID blocked",rejects(TouchInput(ssid:"Lab",password:"testpass",bssid:[1,2,3,4,5,6])))
  check("SSID UTF8 byte limit",rejects(TouchInput(ssid:String(repeating:"ế",count:11),password:"testpass",bssid:mac)))
  check("short WPA2 blocked",rejects(TouchInput(ssid:"Lab",password:"abc",bssid:mac)))
  check("port mark bounds",rejects(input,.v2,4))
  let peer:UInt32=0xac140a02
  let reply=[UInt8(20)]+mac+[172,20,10,2]
  check("v1 ACK candidate",v1.ack(reply,source:peer,host:host)?.ip==peer)
  check("v1 wrong length",v1.ack(Array(reply.dropLast()),source:peer,host:host)==nil)
  check("v1 wrong marker",v1.ack([21]+Array(reply.dropFirst()),source:peer,host:host)==nil)
  check("v1 source mismatch",v1.ack(reply,source:0xac140a03,host:host)==nil)
  check("v2 ACK candidate",v2.ack([1]+mac,source:peer,host:host)?.ip==peer)
  check("v2 too short",v2.ack([1,2],source:peer,host:host)==nil)
  check("outside subnet",v2.ack([1]+mac,source:0xac140a11,host:host)==nil)
  check("host not printer",v2.ack([1]+mac,source:host.ip,host:host)==nil)
  var session=TouchSession(host:host,plan:v1,started:100)
  check("guide first",session.next(now:100,current:host,allowed:true) == .packet(515))
  check("not before interval",session.next(now:101,current:host,allowed:true) == .wait)
  check("guide second",session.next(now:108,current:host,allowed:true) == .packet(514))
  check("datum phase",session.next(now:2100,current:host,allowed:true) == .packet(v1.data[0]))
  check("after transmit wait",session.next(now:45100,current:host,allowed:true) == .wait)
  check("timeout discovery not failure",session.next(now:60100,current:host,allowed:true) == .discover)
  check("terminal once",session.next(now:60101,current:host,allowed:true) == .stop)
  var changed=TouchSession(host:host,plan:v2,started:0)
  check("route change stops",changed.next(now:0,current:TouchHost(index:8,ip:host.ip,mask:host.mask),allowed:true) == .stop)
  var revoked=TouchSession(host:host,plan:v2,started:0)
  check("permission revoked stops",revoked.next(now:0,current:host,allowed:false) == .stop)
  var acked=TouchSession(host:host,plan:v2,started:0)
  check("early ACK rejected",acked.accept([1]+mac,source:peer,now:0,current:host,allowed:true)==nil)
  _=acked.next(now:0,current:host,allowed:true)
  check("v2 ACK schedules discovery",acked.accept([1]+mac,source:peer,now:1,current:host,allowed:true)?.reply==true)
  check("ACK not print",acked.next(now:1,current:host,allowed:true) == .discover)
  check("V1 full independent vector",v1.data == [249,296,156,72,297,176,180,298,69,108,299,76,270,300,166,136,316,250,194,301,244,41,302,204,136,303,114,136,317,137,40,304,137,63,305,60,254,306,221,248,318,58,239,307,91,79,308,268,111,309,216,104,319,219,174,310,57,207,311,75,159,312,267,136,320,108,60,313,132,222,314,281,222,315,106,280,321,269])
  check("V2 full independent vector",v2.data == [1048,1075,1048,1075,99,224,324,464,579,705,836,960,128,128,128,89,200,372,448,622,767,895,987,129,129,129,112,240,320,448,624,752,880,994,130,130,130,80,200,352,480,576,728,888,963])
  print("TOTAL \(count)/38")
 }
}
