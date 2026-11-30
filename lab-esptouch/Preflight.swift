import Foundation

enum PreflightKind: Int32, Hashable { case unknown=0, local=1, excluded=2 }
struct Row: Hashable {
    let index: UInt32; let ip: UInt32; let mask: UInt32; let kind: PreflightKind; let up: Bool; let broadcast: Bool
    var destination: UInt32? { var result:UInt32=0; return xpl_host_broadcast(ip,mask,&result)==0 ? result : nil }
    var raw: XPLRow { XPLRow(index:index,ip:ip,mask:mask,kind:kind.rawValue,up:up ? 1 : 0,broadcast:broadcast ? 1 : 0) }
    init(index:UInt32,ip:UInt32,mask:UInt32,kind:PreflightKind,up:Bool,broadcast:Bool) { self.index=index;self.ip=ip;self.mask=mask;self.kind=kind;self.up=up;self.broadcast=broadcast }
    init(_ r:XPLRow) { self.init(index:r.index,ip:r.ip,mask:r.mask,kind:PreflightKind(rawValue:r.kind) ?? .unknown,up:r.up==1,broadcast:r.broadcast==1) }
}
func candidates(_ rows:[Row])->[Row] { Array(Set(rows.filter{$0.index>0 && $0.up && $0.broadcast && $0.kind == .local && $0.destination != nil})).sorted{($0.index,$0.ip,$0.mask)<($1.index,$1.ip,$1.mask)} }
func choose(_ rows:[Row],_ selected:Row?)->Row? {
    let local=candidates(rows)
    if let selected { return local.contains(selected) ? selected : nil }
    let competing=Set(rows.filter{$0.index>0 && $0.up && $0.broadcast && $0.kind != .excluded})
    return local.count==1 && competing.count==1 ? local.first : nil
}
enum PreflightEvidence: Equatable {case verified,denied,unknown}
struct Approval {var foreground:Bool;var consent:Bool;var hostConfirmed:Bool;var permission:PreflightEvidence;var signed:PreflightEvidence}
enum Mode: Int32 {case broadcast=0,multicast=1}
enum Snapshot {case available([Row]),unavailable}
struct BindResult:Equatable {let code:Int32;let stage:Int32}
enum ResultState:Equatable {case blocked,unavailable,noSelection,contextChanged,bindFailed(BindResult),boundOnly}
// These are externally reviewed facts, not a cryptographic signature checker.
func signingEvidence(expected:String,profileID:String?,appID:String?,profile:Bool?,signature:Bool?,independentlyChecked:Bool)->PreflightEvidence {
    guard independentlyChecked,let profileID,let appID,let profile,let signature else {return .unknown}
    guard let dot=appID.firstIndex(of:"."),dot != appID.startIndex,!expected.isEmpty,!expected.contains("*"),String(appID[appID.index(after:dot)...])==expected,profileID==appID,profile,signature else {return .denied}
    return .verified
}
func preflight(approval:Approval,selected:Row?,mode:Mode,snapshot:()->Snapshot,bind:(Row,Mode)->BindResult)->ResultState {
    guard approval.foreground,approval.consent,approval.hostConfirmed,approval.permission == .verified,approval.signed == .verified else {return .blocked}
    guard case .available(let before)=snapshot() else {return .unavailable}
    guard let row=choose(before,selected) else {return .noSelection}
    guard case .available(let after)=snapshot(),Set(before)==Set(after),choose(after,selected)==row else {return .contextChanged}
    let result=bind(row,mode)
    return result.code==0 && result.stage==5 ? .boundOnly : .bindFailed(result)
}
// Native adapter stays unlinked from application targets. No traffic or permission probe.
func nativeSnapshot()->Snapshot {
    var rows=[XPLRow](repeating:XPLRow(),count:256), n=0
    let code=rows.withUnsafeMutableBufferPointer{xpl_snapshot($0.baseAddress,$0.count,&n)}
    guard code==0,n>=0,n<=rows.count else {return .unavailable}
    return .available(rows.prefix(n).map(Row.init))
}
func nativePreflight(approval:Approval,selected:Row?,mode:Mode)->ResultState {
    preflight(approval:approval,selected:selected,mode:mode,snapshot:nativeSnapshot,bind:{row,mode in
        var stage:Int32=0
        let code=xpl_preflight_bind(row.raw,mode.rawValue,&stage)
        return BindResult(code:code,stage:stage)
    })
}
