import Foundation

// Test-target only. Adapted from esp-smartconfig-dart, Alija Bobija (MIT),
// pinned ab982cec1e56b66340b6dacec27c2b036336d5d5.
// See LICENSE-esp-smartconfig-dart.txt. This is NOT an AP identity or live sender.
// V2 ASCII clear mode, no reserved data; fixtures only, no real password argument.
enum ReferenceOmission {
 enum Sample {case short,aligned
  var bytes:[UInt8] {Array((self == .short ? "testpass" : "fixture12345").utf8)}
 }
 static func header(_ sample:Sample,portMark:Int)->[UInt8] {
  precondition((0...3).contains(portMark))
  let defaultBSSID=[UInt8](repeating:0,count:6)
  var head:[UInt8]=[0,UInt8(sample.bytes.count),0,TouchEncoder.crc(defaultBSSID),UInt8(1|portMark<<3)]
  head.append(TouchEncoder.crc(head));return head
 }
 static func fixture(_ sample:Sample,host:TouchHost,portMark:Int)throws -> PreparedAutoTouch {
  guard host.destination != nil else {throw TouchError.context}
  guard (0...3).contains(portMark) else {throw TouchError.port}
  let p=sample.bytes
  var chunks=[header(sample,portMark:portMark)]
  for offset in stride(from:0,to:p.count,by:6) {chunks.append(Array(p[offset..<min(offset+6,p.count)]))}
  let size=1072+chunks.count-1
  var lengths=[1048,size,1048,size]
  for (index,read) in chunks.enumerated() {
   // The existing Dart ASCII branch checksums bytes actually read, then
   // zero-fills the six-byte bit-plane buffer. Do not checksum the padding.
   let buf=read+Array(repeating:UInt8(0),count:6-read.count)
   let tailIsCRC=index != 0
   if tailIsCRC {lengths += Array(repeating:128+index-1,count:3)}
   for bit in 0..<(tailIsCRC ? 7 : 8) {
    var data=0
    for j in 0..<6 {data |= Int((buf[5-j]>>bit)&1)<<j}
    lengths.append((bit<<7)|64|data)
   }
   if tailIsCRC {lengths.append((7<<7)|64|Int(TouchEncoder.crc(read)))}
  }
  return PreparedAutoTouch(host:host,plan:TouchPlan(version:.v2,guide:[],data:lengths,marker:0,listenPort:[18266,28266,38266,48266][portMark]))
 }
}
