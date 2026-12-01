import Foundation

// Select one current private IPv4 broadcast candidate, not proof of AP identity.
// Actual sockets must independently bind its index and source address.
enum AutoHotspotRoute42 {
    static func select(_ inventory: HostInventory) -> HostRoute? {
        guard case .rows(let rows) = inventory else { return nil }
        let candidates = rows.filter { row in
            let r = row.route
            let a = r.address
            let privateAddress = a >> 24 == 10 || a >> 20 == 0xac1 || a >> 16 == 0xc0a8
            return row.eligible && privateAddress && r.mask.nonzeroBitCount <= 30 &&
                a != (a & r.mask) && a != (a | ~r.mask)
        }.map(\.route)
        guard let first = candidates.first, candidates.allSatisfy({ $0 == first }) else { return nil }
        return first
    }
}
