#if os(iOS)
import Darwin
import Foundation

// Candidate only, not part of any app target. No socket opened until explicit open().
// Caller must identify the actual target local interface; this adapter never guesses it.
final class DarwinHostUDP: HostUDP {
    private var fd: Int32 = -1
    private var uncertain = false
    private var route: HostRoute?
    private func osError(_ step: String) -> HostFailure { .os(step, errno) }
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
                  ip.pointee.sa_family == sa_family_t(AF_INET), mask.pointee.sa_family == sa_family_t(AF_INET),
                  Int(ip.pointee.sa_len) >= MemoryLayout<sockaddr_in>.size,
                  Int(mask.pointee.sa_len) >= MemoryLayout<sockaddr_in>.size,
                  if_nametoindex(name) == target.index,
                  item.ifa_flags & UInt32(IFF_UP | IFF_BROADCAST) == UInt32(IFF_UP | IFF_BROADCAST),
                  item.ifa_flags & UInt32(IFF_LOOPBACK | IFF_POINTOPOINT) == 0 else { continue }
            let addr = ip.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) }
            let netmask = mask.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) }
            if addr == target.address && netmask == target.mask { return true }
        }
        return false
    }
    func open(route target: HostRoute, port: UInt16) throws {
        guard fd < 0, !uncertain else { throw HostFailure.busy }
        guard target.valid, matches(target) else { throw HostFailure.route }
        let s = socket(AF_INET, SOCK_DGRAM, 0)
        guard s >= 0 else { throw osError("socket") }
        fd = s
        do {
            var index = target.index, one: Int32 = 1
            guard setsockopt(s, IPPROTO_IP, IP_BOUND_IF, &index, socklen_t(MemoryLayout<UInt32>.size)) == 0 else { throw osError("IP_BOUND_IF") }
            guard setsockopt(s, SOL_SOCKET, SO_BROADCAST, &one, socklen_t(MemoryLayout<Int32>.size)) == 0 else { throw osError("SO_BROADCAST") }
            let flags = fcntl(s, F_GETFL)
            guard flags >= 0, fcntl(s, F_SETFL, flags | O_NONBLOCK) == 0 else { throw osError("nonblocking") }
            var address = sockaddr(target.address, port)
            let result = withUnsafePointer(to: &address) { $0.withMemoryRebound(to: Darwin.sockaddr.self, capacity: 1) { Darwin.bind(s, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
            if result != 0 { if errno == EADDRINUSE { throw HostFailure.portInUse }; throw osError("bind") }
            var actual = sockaddr_in(), size = socklen_t(MemoryLayout<sockaddr_in>.size)
            let read = withUnsafeMutablePointer(to: &actual) { $0.withMemoryRebound(to: Darwin.sockaddr.self, capacity: 1) { getsockname(s, $0, &size) } }
            guard read == 0 else { throw osError("getsockname") }
            guard size >= socklen_t(MemoryLayout<sockaddr_in>.size), actual.sin_family == sa_family_t(AF_INET), actual.sin_addr.s_addr == target.address.bigEndian, actual.sin_port == port.bigEndian else { throw HostFailure.route }
            route = target
        } catch { try close(); throw error }
    }
    private func send(_ bytes: [UInt8], ip: UInt32, port: UInt16) throws {
        guard fd >= 0, let target = route, matches(target) else { throw HostFailure.route }
        var address = sockaddr(ip, port)
        let count = bytes.withUnsafeBytes { buffer in
            withUnsafePointer(to: &address) { $0.withMemoryRebound(to: Darwin.sockaddr.self, capacity: 1) {
                sendto(fd, buffer.baseAddress, buffer.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            } }
        }
        guard count >= 0 else { throw osError("sendto") }
        guard count == bytes.count else { throw HostFailure.os("short send", EIO) }
    }
    func broadcast(length: Int, fill: UInt8, port: UInt16) throws {
        guard (1...1200).contains(length), fill == 0 || fill == 49, port == 7001 else { throw HostFailure.plan }
        try send(Array(repeating: fill, count: length), ip: UInt32.max, port: port)
    }
    func receive() throws -> HostPacket? {
        guard fd >= 0, let target = route, matches(target) else { throw HostFailure.route }
        var address = sockaddr_in(), size = socklen_t(MemoryLayout<sockaddr_in>.size), bytes = [UInt8](repeating: 0, count: 256)
        let count = bytes.withUnsafeMutableBytes { buffer in
            withUnsafeMutablePointer(to: &address) { $0.withMemoryRebound(to: Darwin.sockaddr.self, capacity: 1) {
                recvfrom(fd, buffer.baseAddress, buffer.count, 0, $0, &size)
            } }
        }
        if count < 0 { if errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR { return nil }; throw osError("recvfrom") }
        guard count < bytes.count, size >= socklen_t(MemoryLayout<sockaddr_in>.size), address.sin_family == sa_family_t(AF_INET) else { return nil }
        return HostPacket(bytes: Array(bytes.prefix(count)), source: UInt32(bigEndian: address.sin_addr.s_addr), port: UInt16(bigEndian: address.sin_port))
    }
    func reply(_ bytes: [UInt8], to packet: HostPacket) throws {
        guard bytes == [1], let target = route, target.peer(packet.source), packet.port != 0 else { throw HostFailure.route }
        try send(bytes, ip: packet.source, port: packet.port)
    }
    func close() throws {
        guard !uncertain else { throw HostFailure.close }
        guard fd >= 0 else { return }
        let s = fd; fd = -1; route = nil
        guard Darwin.close(s) == 0 else { uncertain = true; throw HostFailure.close }
    }
}
#endif
