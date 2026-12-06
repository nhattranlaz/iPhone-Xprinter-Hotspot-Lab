import Foundation

// Pure transport lifecycle. A send result is not a close result.
struct PrintLifecycle35 {
    enum Outcome: Equatable { case sent, probe, failed, abandoned }
    enum Action: Equatable { case none, send, cancel, closed(Outcome), uncertain }
    private(set) var token: UInt64 = 0
    private(set) var active = false
    private(set) var quarantined = false
    private var wantsPrint = false
    private var startedSend = false
    private var outcome: Outcome?
    mutating func begin(print: Bool) -> UInt64? {
        guard !active, !quarantined else { return nil }
        token &+= 1; active=true; wantsPrint=print; startedSend=false; outcome=nil
        return token
    }
    mutating func ready(_ id: UInt64) -> Action {
        guard active, token == id, outcome == nil, !startedSend else { return .none }
        if wantsPrint { startedSend=true; return .send }
        outcome = .probe; return .cancel
    }
    mutating func sent(_ id: UInt64, success: Bool) -> Action {
        guard active, token == id, startedSend, outcome == nil else { return .none }
        outcome = success ? .sent : .failed; return .cancel
    }
    mutating func stop(_ id: UInt64, abandoned: Bool = false) -> Action {
        guard active, token == id else { return .none }
        if outcome == .sent || outcome == .probe {
            // A failure or abandonment during close invalidates the provisional result.
            // The close request and its deadline already exist; do not repeat either.
            outcome = abandoned ? .abandoned : .failed
            return .none
        }
        guard outcome == nil else { return .none }
        outcome = abandoned ? .abandoned : .failed; return .cancel
    }
    mutating func closed(_ id: UInt64) -> Action {
        guard active, token == id else { return .none }
        active=false; let result=outcome ?? .failed; outcome=nil; return .closed(result)
    }
    mutating func closeDeadline(_ id: UInt64) -> Action {
        guard active, token == id, outcome != nil else { return .none }
        active=false; quarantined=true; outcome=nil; return .uncertain
    }
}
