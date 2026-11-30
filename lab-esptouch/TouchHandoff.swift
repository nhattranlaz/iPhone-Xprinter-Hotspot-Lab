import Foundation

// Source-level bridge to the NEW Host Preflight and Discovery contracts.
// No network is opened by these functions, and ACK never authorizes printing.
func touchHost(_ row:Row,approval:Approval,inventory:[Row])->TouchHost? {
 guard approval.foreground,approval.consent,approval.hostConfirmed,approval.permission == .verified,approval.signed == .verified,
       choose(inventory,row)==row,let end=row.destination else{return nil}
 let host=TouchHost(index:row.index,ip:row.ip,mask:row.mask)
 return host.destination==end ? host : nil
}
func touchDiscovery(_ host:TouchHost,records:[Record],transportClosed:Bool,authorized:Bool)->Context? {
 guard transportClosed,authorized,let end=host.destination else{return nil}
 let match=Set(records.filter{$0.index==Int(host.index) && parse($0.ip)==host.ip && parse($0.mask)==host.mask && $0.kind == .local && $0.bound})
 guard match.count==1,let row=match.first,case .success(let context)=resolve(records,selection:row),context.source==host.ip,context.broadcast==end else{return nil}
 return context
}

// Separate, explicitly approved OS-controlled first-join route path.
// No change to the strict touchHost/preflight API and no permission grant inferred.
func firstJoinHost(gate: ExperimentGate, inventory: [Row], selection: Record?) -> (TouchHost, Row)? {
    guard gate.allowed, gate.osControlledFirstJoin, gate.approvedPackagePath else { return nil }
    var selected: Row?
    if let selection {
        guard let ip = parse(selection.ip), let mask = parse(selection.mask) else { return nil }
        let rows = Set(inventory.filter { Int($0.index) == selection.index && $0.ip == ip && $0.mask == mask })
        guard rows.count == 1 else { return nil }
        selected = rows.first
    }
    guard let row = choose(inventory, selected), let end = row.destination else { return nil }
    let host = TouchHost(index: row.index, ip: row.ip, mask: row.mask)
    guard row.mask.nonzeroBitCount >= 24, row.mask.nonzeroBitCount <= 30, host.destination == end else { return nil }
    return (host, row)
}
func firstJoinPreflight(gate: ExperimentGate, selected: Row, snapshot: () -> Snapshot, bind: (Row, Mode) -> BindResult) -> ResultState {
    guard gate.allowed, gate.osControlledFirstJoin, gate.approvedPackagePath else { return .blocked }
    guard case .available(let before) = snapshot() else { return .unavailable }
    guard choose(before, selected) == selected else { return .noSelection }
    guard case .available(let after) = snapshot(), Set(before) == Set(after), choose(after, selected) == selected else { return .contextChanged }
    let result = bind(selected, .broadcast)
    return result.code == 0 && result.stage == 5 ? .boundOnly : .bindFailed(result)
}
func nativeFirstJoinPreflight(gate: ExperimentGate, selected: Row) -> ResultState {
    firstJoinPreflight(gate: gate, selected: selected, snapshot: nativeSnapshot, bind: { row, mode in
        var stage: Int32 = 0
        let code = xpl_preflight_bind(row.raw, mode.rawValue, &stage)
        return BindResult(code: code, stage: stage)
    })
}
