import Foundation
@main struct NativeLockedTests {
 static func main() {
  let h=TouchHost(index:7,ip:0xac140a01,mask:0xfffffff0),c=TouchNativeChannel()
  guard !c.open(host:h,port:18266),c.lastError==ENOTSUP,!c.closureUncertain,!c.broadcast(length:1048,fill:0),c.receive()==nil,c.close() else{exit(1)}
  print("PASS native disabled: ENOTSUP, no socket or datagram")
 }
}
