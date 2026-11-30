import Foundation

struct TouchDatagram {let bytes:[UInt8];let source:UInt32;let port:UInt16}
protocol TouchChannel: AnyObject {
 // Implementations must open one interface/source-bound IPv4 UDP socket, nonblocking.
 func open(host:TouchHost,port:UInt16)->Bool
 func broadcast(length:Int,fill:UInt8)->Bool
 func receive()->TouchDatagram?
 func reply(to:TouchDatagram)->Bool
 func close()->Bool
 // Last fatal operation errno; nil includes empty/nonfatal receive.
 var lastError:Int32? { get }
 var closureUncertain:Bool { get }
}
extension TouchChannel {
 var lastError:Int32? { nil }
 var closureUncertain:Bool { false }
}
enum TouchRunResult:Equatable {case waiting,sent,readyForDiscovery,stopped,transportFailed}
// Foreground single-owner driver. Calls are synchronous; injected channel must not block.
final class TouchDriver {
 private let channel:TouchChannel
 private var session:TouchSession?
 private(set) var closed=true
 private var delivered=false
 var lastError:Int32? { channel.lastError }
 init(channel:TouchChannel){self.channel=channel}
 func start(host:TouchHost,plan:TouchPlan,now:Int,allowed:Bool)->Bool {
  guard closed,session==nil,allowed,host.destination != nil else{return false}
  guard channel.open(host:host,port:plan.listenPort) else{closed = !channel.closureUncertain;return false}
  closed=false;delivered=false;session=TouchSession(host:host,plan:plan,started:now);return true
 }
 func tick(now:Int,current:TouchHost?,allowed:Bool)->TouchRunResult {
  guard var s=session,!closed else{return .stopped}
  guard allowed,current==s.host else{return finish(.stopped)}
  if delivered {
   // Bounded receive processing; stale/unrelated packets are not join evidence.
   for _ in 0..<8 {
    guard let packet=channel.receive() else {
     if channel.lastError != nil {return finish(.transportFailed)}
     break
    }
    if let ack=s.accept(packet.bytes,source:packet.source,now:now,current:current,allowed:allowed) {
     if ack.reply && !channel.reply(to:packet) {return finish(.transportFailed)}
     break
    }
   }
  }
  let step=s.next(now:now,current:current,allowed:allowed);session=s
  switch step {
   case .wait:return .waiting
   case .packet(let size):
    guard channel.broadcast(length:size,fill:s.plan.version == .v1 ? 49 : 0) else{return finish(.transportFailed)}
    delivered=true;return .sent
   case .discover:return finish(.readyForDiscovery)
   case .stop:return finish(.stopped)
  }
 }
 func cancel()->TouchRunResult {finish(.stopped)}
 private func finish(_ result:TouchRunResult)->TouchRunResult {
  session=nil;delivered=false
  if !closed {closed=channel.close()}
  return closed ? result : .transportFailed
 }
}
