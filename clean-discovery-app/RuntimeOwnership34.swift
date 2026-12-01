import Foundation

// Serialized by the main-actor caller. No network or credentials here.
struct RuntimeOwnership34 {
    enum Phase: Equatable { case idle, udp(UInt64), handoff(UInt64), discovery, printing, quarantined }
    enum Terminal { case acknowledged, sentWithoutAck, stopped, closeUncertain }
    private(set) var phase: Phase = .idle
    private(set) var foreground = false
    private var generation: UInt64 = 0
    private var handoffAllowed = false
    var idle: Bool { phase == .idle }
    var provisionBusy: Bool {
        switch phase { case .udp, .handoff: return true; default: return false }
    }
    mutating func setForeground(_ active: Bool) {
        foreground=active
        if !active { interruptProvision() }
    }
    mutating func interruptProvision() {
        handoffAllowed=false
        if case .handoff=phase { phase = .idle }
    }
    mutating func beginProvision(drained: Bool) -> UInt64? {
        guard foreground, idle, drained else { return nil }
        generation &+= 1; phase = .udp(generation); handoffAllowed=true
        return generation
    }
    mutating func endProvision(_ token: UInt64, terminal: Terminal, closed: Bool) {
        guard phase == .udp(token) else { return }
        if !closed || terminal == .closeUncertain { phase = .quarantined }
        else if (terminal == .acknowledged || terminal == .sentWithoutAck) && foreground && handoffAllowed { phase = .handoff(token) }
        else { phase = .idle }
        handoffAllowed=false
    }
    // Consume exactly once. No scan on stale token, loss of foreground, unverified
    // route or incomplete closure. A rejected handoff never retries automatically.
    mutating func takeHandoff(_ token: UInt64, routeVerified: Bool, drained: Bool) -> Bool {
        guard phase == .handoff(token) else { return false }
        guard foreground, routeVerified, drained else { phase = .idle; return false }
        phase = .discovery; return true
    }
    mutating func beginDiscovery(drained: Bool) -> Bool {
        guard foreground, idle, drained else { return false }
        phase = .discovery; return true
    }
    mutating func finishDiscovery(drained: Bool) {
        if phase == .discovery && drained { phase = .idle }
    }
    mutating func beginPrint(drained: Bool) -> Bool {
        guard foreground, idle, drained else { return false }
        phase = .printing; return true
    }
    // Rejected before opening the printer is distinct from a sent command.
    mutating func rejectPrintBeforeOpen() {
        if phase == .printing { phase = .idle }
    }
    mutating func finishPrint(closed: Bool) {
        guard phase == .printing else { return }
        phase = closed ? .idle : .quarantined
    }
}
