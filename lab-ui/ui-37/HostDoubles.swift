import Foundation
final class MemoryUDP37: HostUDP {
    var opens=0, closes=0, sends=0, replies=0
    var packets:[HostPacket]=[]
    var closeFails=false
    func open(route:HostRoute,port:UInt16) throws { opens+=1 }
    func broadcast(length:Int,fill:UInt8,port:UInt16) throws { sends+=1 }
    func receive() throws -> HostPacket? { packets.isEmpty ? nil : packets.removeFirst() }
    func reply(_ bytes:[UInt8],to packet:HostPacket) throws { replies+=1 }
    func close() throws { closes+=1; if closeFails { throw HostFailure.close } }
}
final class TestPulse37: HostPulseToken {
    let step:@MainActor () -> Bool
    var cancelled=false
    init(_ step:@escaping @MainActor () -> Bool) { self.step=step }
    func cancel() { cancelled=true }
    @MainActor func fire() -> Bool { step() }
}
@MainActor enum ProvisionFixture37 {
    static var owner:HostRouteOwner?
    static var release=false
    static var target:HostRoute?
    static var mode:VerifiedProvisionMode33?
}
