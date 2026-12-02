#if os(iOS)
import Darwin
import XPLDarwinIPv4
import Foundation

// One V1 session, two descriptors: a source-bound sender and a wildcard ACK
// listener restricted to the selected interface (SDK V1 accepts broadcast ACK).
// All calls serialized by HostRouteOwner46. Close both before any handoff.
final class DarwinHostUDP: HostUDP {
    private let journal: ConnectionLog44
    init(journal: ConnectionLog44) { self.journal=journal }
    private var tx: Int32 = -1, rx: Int32 = -1
    private var uncertain = false
    private var sendFailures = 0
    private var timing=SendTiming46()
    private var route: HostRoute?
    private func osError(_ step: String) -> HostFailure {
        let code=errno
        journal.add(.failure,"UDP \(step), errno=\(code)")
        if LocalAccess46.permissionRelated(code) {
            journal.add(.failure,"Hệ điều hành từ chối UDP; kiểm tra quyền Mạng cục bộ và Multicast. Chưa xác định nguyên nhân quyền; nhấn lại sau khi cấp quyền.")
        }
        return .os(step,code)
    }
    private func sockaddr(_ ip: UInt32, _ port: UInt16) -> sockaddr_in {
        var a = sockaddr_in(); a.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        a.sin_family = sa_family_t(AF_INET); a.sin_port = port.bigEndian
        a.sin_addr.s_addr = ip.bigEndian; return a
    }
    private func matches(_ target: HostRoute) -> Bool {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let start = head else { return false }
        defer { freeifaddrs(start) }
        var current: UnsafeMutablePointer<ifaddrs>? = start
        while let node = current {
            let item = node.pointee; current = item.ifa_next
            guard let name = item.ifa_name, let ip = item.ifa_addr, let mask = item.ifa_netmask,
                  if_nametoindex(name) == target.index,
                  item.ifa_flags & UInt32(IFF_UP | IFF_BROADCAST) == UInt32(IFF_UP | IFF_BROADCAST),
                  item.ifa_flags & UInt32(IFF_LOOPBACK | IFF_POINTOPOINT) == 0 else { continue }
            var addr: UInt32 = 0, netmask: UInt32 = 0
            guard xpl_read_darwin_ipv4(ip, false, &addr),
                  xpl_read_darwin_ipv4(mask, true, &netmask) else { continue }
            if addr == target.address && netmask == target.mask { return true }
        }
        return false
    }
    private func configure(_ fd:Int32, target:HostRoute, label:String) throws {
        var index=target.index
        guard setsockopt(fd,IPPROTO_IP,IP_BOUND_IF,&index,socklen_t(MemoryLayout<UInt32>.size))==0 else { throw osError(label+" IP_BOUND_IF") }
        var actualIndex:UInt32=0, size=socklen_t(MemoryLayout<UInt32>.size)
        guard getsockopt(fd,IPPROTO_IP,IP_BOUND_IF,&actualIndex,&size)==0 else { throw osError(label+" getsockopt IP_BOUND_IF") }
        guard size==socklen_t(MemoryLayout<UInt32>.size),actualIndex==index else { throw HostFailure.route }
        let flags=fcntl(fd,F_GETFL)
        guard flags>=0,fcntl(fd,F_SETFL,flags|O_NONBLOCK)==0 else { throw osError(label+" nonblocking") }
    }
    private func bindAndVerify(_ fd:Int32, ip:UInt32, port:UInt16, label:String) throws -> UInt16 {
        var address=sockaddr(ip,port)
        let bound=withUnsafePointer(to:&address) { $0.withMemoryRebound(to:Darwin.sockaddr.self,capacity:1) { Darwin.bind(fd,$0,socklen_t(MemoryLayout<sockaddr_in>.size)) } }
        if bound != 0 {
            if errno==EADDRINUSE { journal.add(.failure,"UDP \(label) bind: cổng đang dùng (EADDRINUSE)"); throw HostFailure.portInUse }
            throw osError(label+" bind")
        }
        var actual=sockaddr_in(),size=socklen_t(MemoryLayout<sockaddr_in>.size)
        let read=withUnsafeMutablePointer(to:&actual) { $0.withMemoryRebound(to:Darwin.sockaddr.self,capacity:1) { getsockname(fd,$0,&size) } }
        guard read==0 else { throw osError(label+" getsockname") }
        let actualPort=UInt16(bigEndian:actual.sin_port)
        guard size>=socklen_t(MemoryLayout<sockaddr_in>.size),actual.sin_family==sa_family_t(AF_INET),actual.sin_addr.s_addr==ip.bigEndian,actualPort != 0,port==0 || actualPort==port else { throw HostFailure.route }
        return actualPort
    }
    func open(route target:HostRoute,port:UInt16) throws {
        guard tx<0,rx<0,!uncertain else { throw HostFailure.busy }
        guard target.valid,matches(target),port==18266 else { throw HostFailure.route }
        sendFailures=0;timing=SendTiming46()
        do {
            rx=socket(AF_INET,SOCK_DGRAM,0)
            guard rx>=0 else { throw osError("RX socket") }
            try configure(rx,target:target,label:"RX")
            var one:Int32=1
            guard setsockopt(rx,SOL_SOCKET,SO_BROADCAST,&one,socklen_t(MemoryLayout<Int32>.size))==0 else { throw osError("RX SO_BROADCAST") }
            _=try bindAndVerify(rx,ip:UInt32(INADDR_ANY),port:port,label:"RX")
            journal.add(.success,"UDP ACK listener 0.0.0.0:\(port), interface #\(target.index); quyền Mạng cục bộ chưa xác nhận")
            tx=socket(AF_INET,SOCK_DGRAM,0)
            guard tx>=0 else { throw osError("TX socket") }
            try configure(tx,target:target,label:"TX")
            var local=in_addr(s_addr:target.address.bigEndian)
            guard setsockopt(tx,IPPROTO_IP,IP_MULTICAST_IF,&local,socklen_t(MemoryLayout<in_addr>.size))==0 else { throw osError("TX IP_MULTICAST_IF") }
            var ttl:UInt8=1
            guard setsockopt(tx,IPPROTO_IP,IP_MULTICAST_TTL,&ttl,socklen_t(MemoryLayout<UInt8>.size))==0 else { throw osError("TX IP_MULTICAST_TTL") }
            let sourcePort=try bindAndVerify(tx,ip:target.address,port:0,label:"TX")
            guard matches(target) else { throw HostFailure.route }
            route=target
            journal.add(.info,"ESP-Touch V1 Multicast, UDP 7001, IP_MULTICAST_IF đã đặt")
            journal.add(.success,"UDP TX xác nhận IP nguồn, cổng \(sourcePort); chưa chứng minh RF")
        } catch { try close(); throw error }
    }
    private func send(_ bytes:[UInt8],ip:UInt32,port:UInt16)throws {
        guard tx>=0,rx>=0,let target=route,matches(target) else { throw HostFailure.route }
        var address=sockaddr(ip,port)
        let count=bytes.withUnsafeBytes { buffer in
            withUnsafePointer(to:&address) { $0.withMemoryRebound(to:Darwin.sockaddr.self,capacity:1) {
                sendto(tx,buffer.baseAddress,buffer.count,0,$0,socklen_t(MemoryLayout<sockaddr_in>.size))
            } }
        }
        guard count>=0 else { throw osError("TX sendto") }
        guard count==bytes.count else { throw HostFailure.os("short send",EIO) }
    }
    func transmit(length:Int,destination:UInt32)throws {
        let n=(destination>>16)&255
        guard (40...515).contains(length),(1...100).contains(n),destination==((234<<24)|(n<<16)|(n<<8)|n) else { throw HostFailure.plan }
        do {
            try send(Array(repeating:49,count:length),ip:destination,port:7001)
            timing.accepted(at:DispatchTime.now().uptimeNanoseconds)
        } catch {
            sendFailures+=1
            journal.add(.failure,"UDP lần phát thất bại: \(sendFailures); lỗi \(error)")
            throw error
        }
    }
    func receive()throws->HostPacket? {
        guard rx>=0,tx>=0,let target=route,matches(target) else { throw HostFailure.route }
        var address=sockaddr_in(),size=socklen_t(MemoryLayout<sockaddr_in>.size),bytes=[UInt8](repeating:0,count:256)
        let count=bytes.withUnsafeMutableBytes { buffer in
            withUnsafeMutablePointer(to:&address) { $0.withMemoryRebound(to:Darwin.sockaddr.self,capacity:1) {
                recvfrom(rx,buffer.baseAddress,buffer.count,0,$0,&size)
            } }
        }
        if count<0 { if errno==EAGAIN || errno==EWOULDBLOCK || errno==EINTR { return nil }; throw osError("RX recvfrom") }
        guard count<bytes.count,size>=socklen_t(MemoryLayout<sockaddr_in>.size),address.sin_family==sa_family_t(AF_INET) else { return nil }
        return HostPacket(bytes:Array(bytes.prefix(count)),source:UInt32(bigEndian:address.sin_addr.s_addr),port:UInt16(bigEndian:address.sin_port))
    }
    func close()throws {
        guard !uncertain else { throw HostFailure.close }
        guard tx>=0 || rx>=0 else { return }
        let descriptors=[("TX",tx),("RX",rx)]
        tx = -1;rx = -1;route=nil
        // Attempt both closes, even if one fails; never reuse an uncertain fd.
        for (label,fd) in descriptors where fd>=0 {
            if Darwin.close(fd) != 0 {
                let code=errno;uncertain=true
                journal.add(.failure,"UDP \(label) close errno=\(code)")
            }
        }
        guard !uncertain else { throw HostFailure.close }
        journal.add(.success,"UDP TX/RX đã đóng; lần phát thất bại \(sendFailures)")
        journal.add(.info,timing.summary)
    }
}
#endif
