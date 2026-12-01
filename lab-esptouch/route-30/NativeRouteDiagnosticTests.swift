import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

@main struct NativeRouteDiagnosticTests {
    static func main() {
        var n = 0
        func check(_ name: String, _ pass: Bool) {
            guard pass else { print("FAIL \(name)"); exit(1) }
            n += 1; print("PASS \(name)")
        }
        let flags = UInt32(IFF_UP | IFF_BROADCAST)
        let full = RouteDiagnosticRow(name: "fixture0", index: 7, family: "IPv4", address: "192.0.2.1", mask: "255.255.255.0", flags: flags)
        let partial = RouteDiagnosticRow(name: "fixture0", index: 7, family: "IPv4", address: "192.0.2.1", mask: nil, flags: flags, addressLength: 16, maskLength: 8, maskFamily: AF_INET)
        let v6 = RouteDiagnosticRow(name: "fixture0", index: 7, family: "IPv6", address: nil, mask: nil, flags: 0)
        let noAddress = RouteDiagnosticRow(name: "fixture1", index: 0, family: "no-address", address: nil, mask: nil, flags: 0)
        check("errno preserved", RouteDiagnosticSnapshot.failure(13).summary == "getifaddrs FAIL · errno 13")
        check("error no rows", RouteDiagnosticSnapshot.failure(13).lines.isEmpty)
        check("empty success distinct", RouteDiagnosticSnapshot.success([]).summary == "getifaddrs OK · 0 dòng · IPv4 0 · IPv4 có IP/mask 0")
        let snapshot = RouteDiagnosticSnapshot.success([full,partial,v6,noAddress])
        check("all rows retained", snapshot.lines.count == 4)
        check("IPv4 missing mask counted separately", snapshot.summary == "getifaddrs OK · 4 dòng · IPv4 2 · IPv4 có IP/mask 1")
        check("actual numeric index displayed", full.line.contains("fixture0 #7"))
        check("IPv4 shown", full.line.contains("192.0.2.1"))
        check("mask shown", full.line.contains("255.255.255.0"))
        check("missing mask visible", partial.line.contains("mask —"))
        check("short mask length visible", partial.line.contains("sa_len 16/8"))
        check("mask family visible", partial.line.contains("mask AF \(AF_INET)"))
        check("flags decoded", full.flagNames == "UP,BROADCAST")
        check("flags hex visible", full.line.contains("0x"))
        check("no flags explicit", v6.flagNames == "—")
        check("IPv6 presence retained", v6.line.contains("IPv6"))
        check("missing address row retained", noAddress.line.contains("no-address"))
        check("no inferred hosted AP", !snapshot.summary.contains("Hotspot"))
        // Real local Linux OS inventory only. Do not print local IPs or interface names.
        let actual = NativeRouteDiagnostic.read()
        if case .success(let rows) = actual {
            check("actual getifaddrs success", true)
            check("actual inventory includes IPv4", rows.contains { $0.family == "IPv4" && $0.address != nil })
            check("actual inventory includes loopback", rows.contains { $0.flags & UInt32(IFF_LOOPBACK) != 0 })
            check("actual non-IPv4 rows hide address", rows.filter { $0.family != "IPv4" }.allSatisfy { $0.address == nil && $0.mask == nil })
        } else { check("actual getifaddrs success", false) }
        print("TOTAL \(n)/\(n)")
    }
}
