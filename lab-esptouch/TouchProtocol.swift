import Foundation

// Independently expressed IPv4 ESP-Touch wire format, based on Espressif protocol reference.
// No network API, no logging, no saved credentials. V2 security mode 0 only.
enum TouchVersion { case v1,v2 }
enum TouchError: Error { case credentials, bssid, context, port, padding }
struct TouchInput { let ssid:String;let password:String;let bssid:[UInt8] }
struct TouchHost: Equatable {
 let index:UInt32;let ip:UInt32;let mask:UInt32
 var destination:UInt32? {
  let inv = ~mask, start = ip & mask, end = start | inv
  func region(_ x:UInt32)->Int { x>>24==10 ? 1 : x>>20==0xac1 ? 2 : x>>16==0xc0a8 ? 3 : 0 }
  guard index>0,mask != 0,inv>=3,inv & (inv &+ 1)==0,ip>start,ip<end,region(start)>0,region(start)==region(end) else{return nil}
  return end
 }
 func peer(_ x:UInt32)->Bool { guard let end=destination else{return false};return x>ip & mask && x<end && x != ip }
}
struct TouchAck: Equatable {let ip:UInt32;let mac:[UInt8];let reply:Bool}
struct TouchPlan {
 let version:TouchVersion;let guide:[Int];let data:[Int];let marker:UInt8;let listenPort:UInt16
 func ack(_ bytes:[UInt8],source:UInt32,host:TouchHost)->TouchAck? {
  guard host.peer(source),bytes.count>=7 else{return nil}
  let mac=Array(bytes[1...6]);guard TouchEncoder.validMAC(mac) else{return nil}
  if version == .v1 {
   guard bytes.count==11,bytes[0]==marker,bytes[7...10].reduce(UInt32(0),{($0<<8)|UInt32($1)})==source else{return nil}
  }
  return TouchAck(ip:source,mac:mac,reply:version == .v2)
 }
}
enum TouchEncoder {
 static func validMAC(_ b:[UInt8])->Bool { b.count==6 && b[0]&1==0 && b.contains{$0 != 0} }
 static func crc(_ b:[UInt8])->UInt8 {
  var r:UInt8=0
  for x in b {r ^= x;for _ in 0..<8 {r=(r>>1) ^ (r&1==1 ? 0x8c : 0)}}
  return r
 }
 static func make(_ version:TouchVersion,_ input:TouchInput,host:TouchHost,portMark:Int=0,omitSSID:Bool=false,padding:()->UInt8={UInt8.random(in:0...127)}) throws -> TouchPlan {
  let s=Array(input.ssid.utf8),p=Array(input.password.utf8),mac=input.bssid
  guard (omitSSID ? (version == .v2 && s.isEmpty) : (1...32).contains(s.count)),(8...63).contains(p.count),!s.contains(0),!p.contains(0) else{throw TouchError.credentials}
  guard validMAC(mac) else{throw TouchError.bssid}
  guard host.destination != nil else{throw TouchError.context}
  guard (0...3).contains(portMark),version != .v1 || portMark==0 else{throw TouchError.port}
  let total=9+s.count+p.count
  if version == .v1 {
   var raw:[UInt8]=[UInt8(total),UInt8(p.count),crc(s),crc(mac),0]
   raw += [24,16,8,0].map{UInt8(truncatingIfNeeded:host.ip >> $0)}
   raw += p+s;raw[4]=raw.reduce(0,^)
   var ordered=Array(raw.enumerated()).map{($0.offset,$0.element)}
   for (i,value) in mac.enumerated() {ordered.insert((total+i,value),at:min(5+i*4,ordered.count))}
   let lengths=ordered.flatMap { (i,b)->[Int] in let c=Int(crc([b,UInt8(i)])),v=Int(b);return [40+(c&240)+(v>>4),296+i,40+((c&15)<<4)+(v&15)] }
   return TouchPlan(version:version,guide:[515,514,513,512],data:lengths,marker:UInt8(total),listenPort:18266)
  }
  func high(_ b:[UInt8])->Bool {b.contains{$0>127}}
  func info(_ b:[UInt8])->UInt8 {UInt8(b.count) | (high(b) ? 128 : 0)}
  var head:[UInt8]=[info(s),info(p),0,crc(mac),UInt8(1|portMark<<3)]
  head.append(crc(head))
  var blocks:[([UInt8],Bool)]=[(head,false)]
  for value in [p,s] {
   let encoded=high(value),width=encoded ? 5 : 6
   var padded=value
   while padded.count%width != 0 {let x=padding();guard x<128 else{throw TouchError.padding};padded.append(x)}
   for offset in stride(from:0,to:padded.count,by:width) {
    var b=Array(padded[offset..<(offset+width)])
    if encoded {b.append(crc(b))};blocks.append((b,!encoded))
   }
  }
  var lengths:[Int]=[]
  for (i,block) in blocks.enumerated() {
   let (bytes,tail)=block
   lengths += i==0 ? [1048,1072+blocks.count-1,1048,1072+blocks.count-1] : Array(repeating:128+i-1,count:3)
   for bit in 0..<(tail ? 7 : 8) {
    var packed=0
    for j in 0..<6 {packed |= Int((bytes[5-j]>>bit)&1)<<j}
    lengths.append((bit<<7)|64|packed)
   }
   if tail {lengths.append((7<<7)|64|Int(crc(bytes)))}
  }
  return TouchPlan(version:version,guide:[],data:lengths,marker:0,listenPort:[18266,28266,38266,48266][portMark])
 }
}
// Caller owns the bound socket and monotonic clock. No operation here sends or opens sockets.
enum TouchStep: Equatable {case wait,packet(Int),discover,stop}
struct TouchSession {
 let host:TouchHost;let plan:TouchPlan;let started:Int
 private var cursor=0,phase = -1,last:Int?=nil,terminal=false,accepted=false,sent=false
 init(host:TouchHost,plan:TouchPlan,started:Int){self.host=host;self.plan=plan;self.started=started}
 mutating func next(now:Int,current:TouchHost?,allowed:Bool)->TouchStep {
  guard !terminal else{return .stop}
  guard allowed,current==host,now>=started,last.map({now >= $0}) ?? true else{terminal=true;return .stop}
  let elapsed=now-started,limit=plan.version == .v1 ? 60000 : 90000
  if accepted || elapsed>=limit {terminal=true;return .discover}
  if plan.version == .v1 && elapsed>=45000{return .wait}
  let interval=plan.version == .v1 ? 8 : elapsed>45000 ? 100 : 15
  if let last,now-last<interval{return .wait}
  let nextPhase=plan.version == .v1 ? (elapsed%6000<2000 ? 0 : 1) : 1
  if nextPhase != phase {cursor=0;phase=nextPhase}
  let lengths=phase==0 ? plan.guide : plan.data
  guard !lengths.isEmpty else{terminal=true;return .stop}
  let length=lengths[cursor%lengths.count];cursor+=1;last=now;sent=true;return .packet(length)
 }
 mutating func accept(_ bytes:[UInt8],source:UInt32,now:Int,current:TouchHost?,allowed:Bool)->TouchAck? {
  guard !terminal,!accepted,sent,allowed,current==host,now>=started,last.map({now >= $0}) ?? false,now-started<(plan.version == .v1 ? 60000 : 90000),let ack=plan.ack(bytes,source:source,host:host) else{return nil}
  accepted=true;return ack
 }
}
