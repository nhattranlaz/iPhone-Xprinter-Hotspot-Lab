import Foundation

// Read-only interface inventory, independent of Discovery. A row is not proof
// that it is the interface of the iPhone's own Hotspot.
struct HostInterfaceRow: Equatable {
    let route: HostRoute
    let name: String
    let up: Bool
    let broadcast: Bool
    let excluded: Bool // loopback or point-to-point
    var eligible: Bool { route.valid && up && broadcast && !excluded }
}
enum HostInventory {
    case rows([HostInterfaceRow])
    case unavailable(Int32)
}
enum HostResolution: Equatable {
    case unavailable(Int32), noIPv4, targetUnknown, targetAbsent
    case selected(HostRoute)
    var route: HostRoute? { if case .selected(let value) = self { return value }; return nil }
}
enum HostRouteResolver {
    // verifiedTarget must be obtained independently from current host evidence.
    // A sole IPv4/broadcast interface or its name is not evidence of AP ownership.
    static func resolve(_ inventory: HostInventory, verifiedTarget: HostRoute?) -> HostResolution {
        switch inventory {
        case .unavailable(let code): return .unavailable(code)
        case .rows(let rows):
            guard !rows.isEmpty else { return .noIPv4 }
            guard let target = verifiedTarget else { return .targetUnknown }
            return rows.contains { $0.eligible && $0.route == target } ? .selected(target) : .targetAbsent
        }
    }
}

