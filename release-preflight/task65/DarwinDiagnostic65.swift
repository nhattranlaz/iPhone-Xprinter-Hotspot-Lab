#if os(iOS)
import Foundation
import Darwin

// Dormant research adapter: not in XcodeGen target. No arbitrary send API.
// Experimental fixed local 9000 bind and source-bound unicast receive; exact
// XP-Q200 reply addressing and iOS Hotspot support need real-device validation.
final class DarwinDiagnostic65: DiagnosticUDP65 {
    private var fd:Int32 = -1
    private var route:HostRoute?
    private var uncertain=false, sent=false
    private func failure(_ stage:String)->HostFailure { .os(stage,errno) }
    private func current(_ target:HostRoute)->Bool { AutoHotspotRoute42.select(DarwinHostInventory.read())==target }
    private func address(_ ip:UInt32)->sockaddr_in {
        var a=sockaddr_in(); a.sin_len=UInt8(MemoryLayout<sockaddr_in>.size)
        a.sin_family=sa_family_t(AF_INET); a.sin_port=UInt16(9000).bigEndian; a.sin_addr.s_addr=ip.bigEndian
        return a
    }
    func open(route target:HostRoute)throws {
        guard fd<0,!uncertain else { throw HostFailure.busy }
        guard current(target),SubnetBroadcast46.address(ip:target.address,mask:target.mask) != nil else { throw HostFailure.route }
        fd=socket(AF_INET,SOCK_DGRAM,0)
        guard fd>=0 else { throw failure("diagnostic socket") }
        var index=target.index, actual:UInt32=0, size=socklen_t(MemoryLayout<UInt32>.size), one:Int32=1
        guard setsockopt(fd,IPPROTO_IP,IP_BOUND_IF,&index,size)==0,
              getsockopt(fd,IPPROTO_IP,IP_BOUND_IF,&actual,&size)==0,
              actual==index,size==socklen_t(MemoryLayout<UInt32>.size) else { throw failure("diagnostic interface") }
        guard setsockopt(fd,SOL_SOCKET,SO_BROADCAST,&one,socklen_t(MemoryLayout<Int32>.size))==0 else { throw failure("diagnostic broadcast") }
        let flags=fcntl(fd,F_GETFL)
        guard flags>=0,fcntl(fd,F_SETFL,flags|O_NONBLOCK)==0 else { throw failure("diagnostic nonblocking") }
        var local=address(target.address)
        let bound=withUnsafePointer(to:&local){$0.withMemoryRebound(to:Darwin.sockaddr.self,capacity:1){Darwin.bind(fd,$0,socklen_t(MemoryLayout<sockaddr_in>.size))}}
        guard bound==0 else { throw failure("diagnostic bind") }
        var verified=sockaddr_in(), len=socklen_t(MemoryLayout<sockaddr_in>.size)
        let read=withUnsafeMutablePointer(to:&verified){$0.withMemoryRebound(to:Darwin.sockaddr.self,capacity:1){getsockname(fd,$0,&len)}}
        guard read==0,len>=socklen_t(MemoryLayout<sockaddr_in>.size),verified.sin_family==sa_family_t(AF_INET),verified.sin_addr.s_addr==target.address.bigEndian,verified.sin_port==UInt16(9000).bigEndian,current(target) else { throw HostFailure.route }
        route=target;sent=false
    }
    func find()throws {
        guard fd>=0,!sent,let route,current(route),let broadcast=SubnetBroadcast46.address(ip:route.address,mask:route.mask) else { throw HostFailure.route }
        sent=true // even if send fails, no retry
        var dest=address(broadcast)
        let bytes=Array("XP0001FIND".utf8)
        let n=bytes.withUnsafeBytes{buffer in withUnsafePointer(to:&dest){$0.withMemoryRebound(to:Darwin.sockaddr.self,capacity:1){sendto(fd,buffer.baseAddress,buffer.count,0,$0,socklen_t(MemoryLayout<sockaddr_in>.size))}}}
        guard n==bytes.count else { throw failure("diagnostic send") }
    }
    func receive()throws->HostPacket? {
        guard fd>=0,sent,let route,current(route) else { throw HostFailure.route }
        var source=sockaddr_in(),len=socklen_t(MemoryLayout<sockaddr_in>.size),bytes=[UInt8](repeating:0,count:513)
        let n=bytes.withUnsafeMutableBytes{buffer in withUnsafeMutablePointer(to:&source){$0.withMemoryRebound(to:Darwin.sockaddr.self,capacity:1){recvfrom(fd,buffer.baseAddress,buffer.count,0,$0,&len)}}}
        if n<0 { if errno==EAGAIN || errno==EWOULDBLOCK || errno==EINTR { return nil };throw failure("diagnostic receive") }
        guard len>=socklen_t(MemoryLayout<sockaddr_in>.size),source.sin_family==sa_family_t(AF_INET) else { return nil }
        // 513 bytes indicates an oversized/truncated datagram; the decoder rejects it.
        return HostPacket(bytes:Array(bytes.prefix(n)),source:UInt32(bigEndian:source.sin_addr.s_addr),port:UInt16(bigEndian:source.sin_port))
    }
    func close()throws {
        guard !uncertain else { throw HostFailure.close }
        let old=fd;fd = -1;route=nil;sent=false
        if old>=0,Darwin.close(old) != 0 { uncertain=true;throw HostFailure.close }
    }
}
#endif
