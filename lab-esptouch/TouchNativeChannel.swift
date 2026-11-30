import Foundation

// Compile-time native gate in TouchNative.c; no default enabled path.
final class TouchNativeChannel:TouchChannel {
 private var fd:Int32 = -1
 private var host:TouchHost?
 func open(host:TouchHost,port:UInt16)->Bool {
  guard fd<0,host.destination != nil else{return false}
  var next:Int32 = -1
  guard xpl_touch_open(host.index,host.ip,host.mask,port,&next)==0,next>=0 else{return false}
  fd=next;self.host=host;return true
 }
 func broadcast(length:Int,fill:UInt8)->Bool {
  guard fd>=0,let dest=host?.destination,length>0,length<=1200 else{return false}
  return xpl_touch_send(fd,dest,length,fill)==0
 }
 func receive()->TouchDatagram? {
  guard fd>=0 else{return nil}
  var bytes=[UInt8](repeating:0,count:256),length=0,source:UInt32=0,port:UInt16=0
  let code=bytes.withUnsafeMutableBufferPointer{xpl_touch_receive(fd,$0.baseAddress,$0.count,&length,&source,&port)}
  guard code==0,length>=7,length<bytes.count,host?.peer(source)==true,port>0 else{return nil}
  return TouchDatagram(bytes:Array(bytes.prefix(length)),source:source,port:port)
 }
 func reply(to packet:TouchDatagram)->Bool {
  guard fd>=0,host?.peer(packet.source)==true,packet.port>0 else{return false}
  return xpl_touch_reply(fd,packet.source,packet.port)==0
 }
 func close()->Bool {
  guard fd>=0 else{return host==nil}
  let result=xpl_touch_close(fd);fd = -1
  // Never retry close on a possibly reused descriptor. Failure locks this channel.
  if result==0 {host=nil};return result==0
 }
}
