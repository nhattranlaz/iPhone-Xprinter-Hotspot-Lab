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

protocol HostPulseToken: AnyObject { func cancel() }
private final class TaskPulseToken: HostPulseToken {
    let task: Task<Void,Never>
    init(_ task: Task<Void,Never>) { self.task = task }
    func cancel() { task.cancel() }
    deinit { task.cancel() }
}
typealias HostSchedule = (@escaping @MainActor () -> Bool) -> HostPulseToken

// One serial owner; no password or plan factory retained after start.
// The app must forward foreground/background changes when eventually integrated.
@MainActor final class HostRouteOwner {
    private let session: HostSession
    private let inventory: () -> HostInventory
    private let clock: () -> Int64
    private let schedule: HostSchedule
    private var pulse: HostPulseToken?
    private var target: HostRoute?
    private var generation: UInt64 = 0
    private var foreground = false
    private(set) var resolution: HostResolution = .targetUnknown
    private(set) var update = HostUpdate(status: .idle, response: nil, sentCount: 0)
    var active: Bool { session.active }
    init(udp: HostUDP, inventory: @escaping () -> HostInventory,
         clock: @escaping () -> Int64 = { Int64(DispatchTime.now().uptimeNanoseconds / 1_000_000) },
         schedule: @escaping HostSchedule = HostRouteOwner.taskSchedule) {
        self.session = HostSession(udp: udp); self.inventory = inventory
        self.clock = clock; self.schedule = schedule
    }
    nonisolated static func taskSchedule(_ step: @escaping @MainActor () -> Bool) -> HostPulseToken {
        TaskPulseToken(Task { @MainActor in
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 2_000_000) } catch { break }
                guard !Task.isCancelled, step() else { break }
            }
        })
    }
    private func stopPulse() { generation &+= 1; pulse?.cancel(); pulse = nil; target = nil }
    func setForeground(_ value: Bool) {
        foreground = value
        if !value { _ = cancel() }
    }
    @discardableResult func start(version: WireVersion, verifiedTarget: HostRoute?, makePlan: (Int) throws -> WirePlan) -> HostUpdate {
        guard !active else { return HostUpdate(status: .failed(.busy), response: nil, sentCount: update.sentCount) }
        guard foreground else {
            update = HostUpdate(status: .cancelled, response: nil, sentCount: 0); return update
        }
        resolution = HostRouteResolver.resolve(inventory(), verifiedTarget: verifiedTarget)
        guard let chosen = resolution.route else {
            update = HostUpdate(status: .failed(.route), response: nil, sentCount: 0); return update
        }
        update = session.start(version: version, route: chosen, now: clock(), makePlan: makePlan)
        guard active else { return update }
        target = chosen; generation &+= 1; let id = generation
        pulse = schedule { [weak self] in
            guard let self, self.generation == id, self.active else { return false }
            self.tick(); return self.generation == id && self.active
        }
        return update
    }
    private func tick() {
        resolution = HostRouteResolver.resolve(inventory(), verifiedTarget: target)
        update = session.poll(now: clock(), currentRoute: resolution.route)
        if !active { stopPulse() }
    }
    @discardableResult func cancel() -> HostUpdate {
        stopPulse()
        if active { update = session.cancel() }
        return update
    }
    deinit { pulse?.cancel(); _ = session.cancel() }
}
