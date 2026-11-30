import Foundation
@main struct NativeTests {
 static func main() {
  let h=TouchHost(index:7,ip:0xac140a01,mask:0xfffffff0),c=TouchNativeChannel()
  guard !c.open(host:h,port:18266),!c.broadcast(length:515,fill:49),c.receive()==nil,c.close() else{exit(1)}
  print("PASS native disabled: no socket or datagram")
 }
}
