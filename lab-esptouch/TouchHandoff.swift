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
