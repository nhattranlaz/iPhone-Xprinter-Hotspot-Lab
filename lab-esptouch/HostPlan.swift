import Foundation

enum InterfaceKind: Hashable { case local, excluded, unknown }
struct HostRecord: Hashable {
    let index: UInt32; let ip: UInt32; let mask: UInt32
    let kind: InterfaceKind; let up: Bool; let broadcast: Bool
}
enum Evidence { case verified, denied, unknown }
struct Gate {
    var foreground: Bool; var consent: Bool; var hotspotConfirmed: Bool
    var entitlement: Evidence; var permission: Evidence
}
struct HostPlan: Equatable {
    let record: HostRecord; let destination: UInt32
}
enum Block: Equatable { case foreground, consent, hotspot, entitlement, permission, noContext, ambiguous, invalidAddress }
enum PlanResult: Equatable { case planned(HostPlan), blocked(Block) }
func plan(_ records: [HostRecord], selected: HostRecord? = nil, gate: Gate) -> PlanResult {
    guard gate.foreground else { return .blocked(.foreground) }
    guard gate.consent else { return .blocked(.consent) }
    guard gate.hotspotConfirmed else { return .blocked(.hotspot) }
    guard gate.entitlement == .verified else { return .blocked(.entitlement) }
    guard gate.permission == .verified else { return .blocked(.permission) }
    let eligible = Set(records.filter { $0.index > 0 && $0.up && $0.broadcast && $0.kind != .excluded })
    let r: HostRecord
    if let selected {
        guard eligible.contains(selected), selected.kind == .local else { return .blocked(.noContext) }
        r=selected
    } else {
        guard !eligible.isEmpty else { return .blocked(.noContext) }
        guard eligible.count == 1 else { return .blocked(.ambiguous) }
        guard let first=eligible.first, first.kind == .local else { return .blocked(.noContext) }
        r=first
    }
    var destination: UInt32=0
    guard xpl_host_broadcast(r.ip,r.mask,&destination)==0 else { return .blocked(.invalidAddress) }
    return .planned(HostPlan(record:r,destination:destination))
}
enum DiagnosticResult: Equatable { case dryRun, blocked }
// This layer has no socket or credential API. Revalidation does not prove radio emission.
func diagnose(_ expected: HostPlan, current: [HostRecord], gate: Gate) -> DiagnosticResult {
    plan(current,selected:expected.record,gate:gate) == .planned(expected) ? .dryRun : .blocked
}
