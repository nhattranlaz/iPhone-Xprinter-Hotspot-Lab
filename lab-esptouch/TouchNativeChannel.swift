import Foundation

// Compile-time native gate in TouchNative.c; no default enabled path.
final class TouchNativeChannel:TouchChannel {
 private var fd:Int32 = -1
 private var host:TouchHost?
 private(set) var lastError:Int32?
 var closureUncertain:Bool { fd<0 && host != nil }
 func open(host:TouchHost,port:UInt16)->Bool {
  guard fd<0,self.host==nil,host.destination != nil else{lastError=EINVAL;return false}
  var next:Int32 = -1
  let code=xpl_touch_open(host.index,host.ip,host.mask,port,&next)
  guard code==0,next>=0 else {
   if next == -2 {self.host=host} // native close failed during open; quarantine
   lastError=code==0 ? EIO : code;return false
  }
  fd=next;self.host=host;lastError=nil;return true
 }
 func broadcast(length:Int,fill:UInt8)->Bool {
  guard fd>=0,let dest=host?.destination,length>0,length<=1200 else{lastError=EINVAL;return false}
  let code=xpl_touch_send(fd,dest,length,fill);lastError=code==0 ? nil : code;return code==0
 }
 func receive()->TouchDatagram? {
  guard fd>=0 else{lastError=EBADF;return nil}
  var bytes=[UInt8](repeating:0,count:256),length=0,source:UInt32=0,port:UInt16=0
  let code=bytes.withUnsafeMutableBufferPointer{xpl_touch_receive(fd,$0.baseAddress,$0.count,&length,&source,&port)}
  if code != 0 {
   // No data, interrupted call or malformed datagram is not a fatal route error.
   lastError=[EAGAIN,EWOULDBLOCK,EINTR,EMSGSIZE,EPROTO].contains(code) ? nil : code
   return nil
  }
  lastError=nil
  guard length>=7,length<bytes.count,host?.peer(source)==true,port>0 else{return nil}
  return TouchDatagram(bytes:Array(bytes.prefix(length)),source:source,port:port)
 }
 func reply(to packet:TouchDatagram)->Bool {
  guard fd>=0,host?.peer(packet.source)==true,packet.port>0 else{lastError=EINVAL;return false}
  let code=xpl_touch_reply(fd,packet.source,packet.port);lastError=code==0 ? nil : code;return code==0
 }
 func close()->Bool {
  guard fd>=0 else{return host==nil}
  let result=xpl_touch_close(fd);fd = -1
  // Never retry close on a possibly reused descriptor. Failure locks this channel.
  if result==0 {host=nil} else {lastError=result};return result==0
 }
}
