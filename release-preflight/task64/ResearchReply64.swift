import Foundation

// Research only. Wire layout from printer_label 2.5.4 parseReply documentation.
// No socket, transport, provisioning, identity persistence or printer command.
// XP-Q200 Wi-Fi compatibility is NOT established by these synthetic fixtures.
struct ResearchReply64: Equatable, Hashable {
    let mac: [UInt8]
    let ip: UInt32
    let mask: UInt32
    let gateway: UInt32
    let dhcp: Bool?

    static func validMAC(_ bytes: [UInt8]) -> Bool {
        bytes.count == 6 && bytes[0] & 1 == 0 && bytes.contains { $0 != 0 }
    }
    static func decode(_ bytes: [UInt8], source: UInt32, context: Context) -> Self? {
        // 33 is the reference minimum; 512 is an offline research input cap.
        guard (33...512).contains(bytes.count),
              bytes.prefix(11).elementsEqual("XP0001FOUND".utf8) else { return nil }
        let mac = Array(bytes[11..<17])
        guard validMAC(mac) else { return nil }
        func ipv4(_ offset: Int) -> UInt32 {
            bytes[offset..<(offset+4)].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        }
        let address = ipv4(19), mask = ipv4(23)
        // Stricter than the reference: a local candidate must report the actual
        // source IP and current subnet. No out-of-subnet discovery/repair.
        guard address == source, context.peers.contains(address),
              mask == ~(context.broadcast ^ context.network) else { return nil }
        let dhcp: Bool?
        if bytes.count >= 34 {
            guard bytes[33] <= 1 else { return nil }
            dhcp = bytes[33] == 1
        } else { dhcp = nil }
        return Self(mac:mac,ip:address,mask:mask,gateway:ipv4(27),dhcp:dhcp)
    }
    // A research match is NOT authorization to print. In production, enrollment,
    // native capability, generation/freshness and same-transport checks are needed.
    static func match(enrolledMAC: [UInt8]?, replies: [Self]) -> Self? {
        guard let enrolledMAC, validMAC(enrolledMAC) else { return nil }
        let unique = Set(replies)
        let matching = unique.filter { $0.mac == enrolledMAC }
        guard matching.count == 1, let target = matching.first,
              unique.filter({ $0.ip == target.ip }).count == 1 else { return nil }
        return target
    }
}
