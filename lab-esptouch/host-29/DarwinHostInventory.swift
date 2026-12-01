#if os(iOS)
import Darwin

// Public BSD inventory only. No socket, no transmission, no hardcoded names.
// Returns raw IPv4 rows including unsuitable interfaces for local diagnostics.
// This does not identify the hosted AP by itself.
enum DarwinHostInventory {
    static func read() -> HostInventory {
        var head: UnsafeMutablePointer<ifaddrs>?
        if getifaddrs(&head) != 0 { return .unavailable(errno) }
        guard let start = head else { return .rows([]) }
        defer { freeifaddrs(start) }
        var rows: [HostInterfaceRow] = [], cursor: UnsafeMutablePointer<ifaddrs>? = start
        while let node = cursor {
            let item = node.pointee; cursor = item.ifa_next
            guard let name = item.ifa_name, let ip = item.ifa_addr, let mask = item.ifa_netmask,
                  ip.pointee.sa_family == sa_family_t(AF_INET), mask.pointee.sa_family == sa_family_t(AF_INET),
                  Int(ip.pointee.sa_len) >= MemoryLayout<sockaddr_in>.size,
                  Int(mask.pointee.sa_len) >= MemoryLayout<sockaddr_in>.size else { continue }
            let addr = ip.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) }
            let netmask = mask.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) }
            let flags = item.ifa_flags
            rows.append(HostInterfaceRow(route: HostRoute(index: if_nametoindex(name), address: addr, mask: netmask),
                                         name: String(cString: name), up: flags & UInt32(IFF_UP) != 0,
                                         broadcast: flags & UInt32(IFF_BROADCAST) != 0,
                                         excluded: flags & UInt32(IFF_LOOPBACK | IFF_POINTOPOINT) != 0))
        }
        return .rows(rows)
    }
}
#endif
