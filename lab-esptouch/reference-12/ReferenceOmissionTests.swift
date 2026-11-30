import Foundation
@main struct ReferenceTests {
 static func main() throws {
  var n=0
  func check(_ name:String,_ ok:Bool){guard ok else{print("FAIL \(name)");exit(1)};n+=1;print("PASS \(name)")}
  let host=TouchHost(index:7,ip:0xac140a01,mask:0xfffffff0)
  let fixture=try ReferenceOmission.fixture(.short,host:host,portMark:0)
  check("R01 V2 only",fixture.plan.version == .v2)
  check("R02 exact host",fixture.host==host)
  check("R03 zero BSSID header CRC",ReferenceOmission.header(.short,portMark:0)[3]==0)
  check("R04 SSID length zero",ReferenceOmission.header(.short,portMark:0)[0]==0)
  check("R05 password length",ReferenceOmission.header(.short,portMark:0)[1]==8)
  check("R06 full short vector",fixture.plan.data == shortVector)
  let aligned=try ReferenceOmission.fixture(.aligned,host:host,portMark:2)
  check("R07 full aligned vector",aligned.plan.data == alignedVector)
  check("R08 port mark",aligned.plan.listenPort==38266)
  check("R09 invalid host",(try? ReferenceOmission.fixture(.short,host:TouchHost(index:0,ip:host.ip,mask:host.mask),portMark:0))==nil)
  check("R10 bad port",(try? ReferenceOmission.fixture(.short,host:host,portMark:4))==nil)
  let empty=TouchInput(ssid:"",password:"testpass",bssid:[0,0,0,0,0,0])
  check("R11 strict V2 still rejects",(try? TouchEncoder.make(.v2,empty,host:host,omitSSID:true))==nil)
  check("R12 strict V1 still rejects",(try? TouchEncoder.make(.v1,empty,host:host))==nil)
  check("R13 default policy unchanged",autoConnectDecision(scan:.none,version:.v2,identity:nil,host:host) == .identityUnavailable)
  let c=ReferenceMemoryChannel(),flow=AutoConnectFlow(driver:TouchDriver(channel:c))
  var handoffs=0
  let other=TouchHost(index:8,ip:host.ip,mask:host.mask)
  check("R14 stale host blocked",!flow.start(fixture,current:other,allowed:true,discoveryIdle:true,now:0) && c.opens==0)
  check("R15 busy Discovery blocked",!flow.start(fixture,current:host,allowed:true,discoveryIdle:false,now:0) && c.opens==0)
  check("R16 gate blocked",!flow.start(fixture,current:host,allowed:false,discoveryIdle:true,now:0) && c.opens==0)
  check("R17 starts fake channel",flow.start(fixture,current:host,allowed:true,discoveryIdle:true,now:0))
  func tick(_ time:Int,_ current:TouchHost?=host,_ allowed:Bool=true)->TouchRunResult {
   flow.tick(now:time,current:current,allowed:allowed,discoveryIdle:true,handoff:{_ in handoffs+=1;return true})
  }
  check("R18 fake sends sync",tick(0) == .sent && c.lengths==[1048])
  check("R19 no premature handoff",tick(1) == .waiting && handoffs==0)
  check("R20 timeout closes before handoff",tick(90000) == .readyForDiscovery && c.closes==1 && handoffs==1)
  check("R21 handoff once",tick(90001) == .stopped && handoffs==1)
  check("R22 restart simulation",flow.start(fixture,current:host,allowed:true,discoveryIdle:true,now:0))
  check("R23 drift cancels",tick(0,other) == .stopped && handoffs==1 && c.closes==2)
  check("R24 restart simulation",flow.start(fixture,current:host,allowed:true,discoveryIdle:true,now:0))
  check("R25 revoked gate cancels",tick(0,host,false) == .stopped && handoffs==1 && c.closes==3)
  let row=Row(index:host.index,ip:host.ip,mask:host.mask,kind:.local,up:true,broadcast:true)
  let gate=Approval(foreground:true,consent:true,hostConfirmed:true,permission:.verified,signed:.verified)
  check("R26 actual Preflight host",touchHost(row,approval:gate,inventory:[row])==host)
  var denied=gate;denied.signed = .unknown
  check("R27 actual Preflight rejects unknown signing",touchHost(row,approval:denied,inventory:[row])==nil)
  let record=Record(index:Int(host.index),ip:format(host.ip),mask:format(host.mask),kind:.local,bound:true)
  check("R28 actual Discovery rejects open transport",touchDiscovery(host,records:[record],transportClosed:false,authorized:true)==nil)
  check("R29 actual Discovery rejects stale interface",touchDiscovery(other,records:[record],transportClosed:true,authorized:true)==nil)
  let channel=ReferenceMemoryChannel(),connected=AutoConnectFlow(driver:TouchDriver(channel:channel))
  var machine=Machine(profile:nil)
  check("R30 starts through actual Preflight context",connected.start(fixture,current:touchHost(row,approval:gate,inventory:[row]),allowed:true,discoveryIdle:true,now:0))
  _=connected.tick(now:0,current:host,allowed:true,discoveryIdle:true,handoff:{_ in false})
  let end=connected.tick(now:90000,current:host,allowed:true,discoveryIdle:true,handoff:{h in
   guard let context=touchDiscovery(h,records:[record],transportClosed:channel.closes==1,authorized:true) else{return false}
   machine.start(context,now:90000,authorized:true);return machine.state == .searching
  })
  check("R31 actual Discovery starts after close",end == .readyForDiscovery && machine.requests.count==13 && channel.closes==1)
  check("R32 no print or verified IP",machine.handoff(now:90000)==nil && machine.requests.allSatisfy{$0.payload.isEmpty && $0.port==9100})
  let peer=machine.requests[0].ip
  for request in machine.requests {machine.complete(epoch:request.epoch,ip:request.ip,result:request.ip==peer ? .open : .refused,route:true,now:90001)}
  check("R33 open port only candidate",machine.state == .candidates && machine.handoff(now:90002)==nil)
  print("TOTAL \(n)/33")
 }
}
final class ReferenceMemoryChannel:TouchChannel {
 var opens=0,closes=0,lengths:[Int]=[]
 func open(host:TouchHost,port:UInt16)->Bool {opens+=1;return true}
 func broadcast(length:Int,fill:UInt8)->Bool {lengths.append(length);return fill==0}
 func receive()->TouchDatagram? {nil}
 func reply(to:TouchDatagram)->Bool {false}
 func close()->Bool {closes+=1;return true}
}
let shortVector: [Int] = [1048, 1074, 1048, 1074, 66, 193, 320, 464, 576, 704, 833, 960, 128, 128, 128, 89, 200, 372, 448, 622, 767, 895, 987, 129, 129, 129, 112, 240, 320, 448, 624, 752, 880, 1017]
let alignedVector: [Int] = [1048, 1074, 1048, 1074, 67, 192, 336, 464, 579, 704, 833, 961, 128, 128, 128, 82, 225, 358, 472, 591, 767, 895, 987, 129, 129, 129, 117, 204, 355, 448, 607, 767, 864, 963]
