import Foundation
#if canImport(Darwin)
import Darwin
import XPLDarwinIPv4
#elseif canImport(Glibc)
import Glibc
#endif

// Read-only inventory. No sockets, scans, credentials, route selection or persistence.
struct RouteDiagnosticRow: Equatable {
    let name: String
    let index: UInt32
    let family: String
    let address: String?
    let mask: String?
    let flags: UInt32
    var addressLength: Int? = nil
    var maskLength: Int? = nil
    var maskFamily: Int32? = nil
    var line: String {
        "\(name) #\(index) · \(family) · IP \(address ?? "—") · mask \(mask ?? "—") · sa_len \(addressLength.map(String.init) ?? "—")/\(maskLength.map(String.init) ?? "—") · mask AF \(maskFamily.map(String.init) ?? "—") · flags 0x\(String(flags, radix: 16)) [\(flagNames)]"
    }
    var flagNames: String {
        var names: [String] = []
        if flags & UInt32(IFF_UP) != 0 { names.append("UP") }
        if flags & UInt32(IFF_RUNNING) != 0 { names.append("RUNNING") }
        if flags & UInt32(IFF_BROADCAST) != 0 { names.append("BROADCAST") }
        if flags & UInt32(IFF_LOOPBACK) != 0 { names.append("LOOPBACK") }
        if flags & UInt32(IFF_POINTOPOINT) != 0 { names.append("POINTOPOINT") }
        if flags & UInt32(IFF_MULTICAST) != 0 { names.append("MULTICAST") }
        return names.isEmpty ? "—" : names.joined(separator: ",")
    }
}
enum RouteDiagnosticSnapshot: Equatable {
    case failure(Int32)
    case success([RouteDiagnosticRow])
    var summary: String {
        switch self {
        case .failure(let code): return "getifaddrs FAIL · errno \(code)"
        case .success(let rows):
            let v4 = rows.filter { $0.family == "IPv4" }
            let usable = v4.filter { $0.address != nil && $0.mask != nil }
            return "getifaddrs OK · \(rows.count) dòng · IPv4 \(v4.count) · IPv4 có IP/mask \(usable.count)"
        }
    }
    var lines: [String] {
        guard case .success(let rows) = self else { return [] }
        return rows.map(\.line)
    }
}
enum NativeRouteDiagnostic {
    private static func familyOf(_ pointer: UnsafeMutablePointer<sockaddr>?) -> Int32? {
        guard let pointer else { return nil }
        #if canImport(Darwin)
        guard Int(pointer.pointee.sa_len) >= 2 else { return nil }
        #endif
        return Int32(pointer.pointee.sa_family)
    }
    private static func ipv4(_ pointer: UnsafeMutablePointer<sockaddr>?, mask: Bool = false) -> String? {
        guard let pointer else { return nil }
        #if canImport(Darwin)
        var value: UInt32 = 0
        guard xpl_read_darwin_ipv4(pointer, mask, &value) else { return nil }
        #else
        guard familyOf(pointer) == AF_INET else { return nil }
        let value = pointer.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) }
        #endif
        return [24,16,8,0].map { String((value >> $0) & 255) }.joined(separator: ".")
    }
    private static func length(_ pointer: UnsafeMutablePointer<sockaddr>?) -> Int? {
        #if canImport(Darwin)
        return pointer.map { Int($0.pointee.sa_len) }
        #else
        return nil
        #endif
    }
    static func read() -> RouteDiagnosticSnapshot {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0 else { return .failure(errno) }
        guard let first = head else { return .success([]) }
        defer { freeifaddrs(first) }
        var rows: [RouteDiagnosticRow] = [], cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let node = cursor {
            let item = node.pointee; cursor = item.ifa_next
            let name = item.ifa_name.map { String(cString: $0) } ?? "—"
            let index = item.ifa_name.map { if_nametoindex($0) } ?? 0
            let family: String
            switch familyOf(item.ifa_addr) {
            case .some(AF_INET): family = "IPv4"
            case .some(AF_INET6): family = "IPv6"
            case .some(let number): family = "AF_\(number)"
            case .none: family = "no-address"
            }
            // Never read hardware MAC or IPv6 addresses. Keep every row, including missing IPv4 mask.
            rows.append(RouteDiagnosticRow(name: name, index: index, family: family,
                                           address: ipv4(item.ifa_addr), mask: family == "IPv4" ? ipv4(item.ifa_netmask, mask: true) : nil, flags: item.ifa_flags,
                                           addressLength: length(item.ifa_addr), maskLength: length(item.ifa_netmask),
                                           maskFamily: familyOf(item.ifa_netmask)))
        }
        return .success(rows.sorted { ($0.name,$0.index,$0.family,$0.address ?? "",$0.mask ?? "",$0.flags) < ($1.name,$1.index,$1.family,$1.address ?? "",$1.mask ?? "",$1.flags) })
    }
}
