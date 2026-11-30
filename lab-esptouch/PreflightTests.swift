import Foundation
@main struct Tests {
 static func main() {
  var n=0
  func check(_ name:String,_ pass:Bool) { guard pass else { print("FAIL \(name)"); exit(1) }; n+=1; print("PASS \(name)") }
  let a=Row(index:5,ip:0xac140a01,mask:0xfffffff0,kind:.local,up:true,broadcast:true)
  let b=Row(index:6,ip:0xc0a80101,mask:0xffffff00,kind:.local,up:true,broadcast:true)
  let unknown=Row(index:7,ip:a.ip,mask:a.mask,kind:.unknown,up:true,broadcast:true)
  let g=Approval(foreground:true,consent:true,hostConfirmed:true,permission:.verified,signed:.verified)
  var gate=g, rows=[a], calls=0, snapshots=0, outcome=BindResult(code:0,stage:5)
  func run(_ selected:Row?=nil,_ mode:Mode = .broadcast)->ResultState {
   preflight(approval:gate,selected:selected,mode:mode,snapshot:{ snapshots+=1; return .available(rows) },bind:{ row, m in calls+=1; return row==a && m==mode ? outcome : BindResult(code:9,stage:0) })
  }
  check("P01 local candidate", candidates([a]) == [a])
  check("P02 deduplicate",candidates([a,a]) == [a])
  check("P03 unknown not candidate",candidates([unknown]).isEmpty)
  check("P04 no auto choice with competitor",choose([a,unknown],nil)==nil)
  check("P05 explicit local selection",choose([a,unknown],a)==a)
  check("P06 multiple local ambiguous",choose([a,b],nil)==nil)
  check("P07 stale selection",choose([b],a)==nil)
  let bad=Row(index:5,ip:a.ip,mask:0xff00ff00,kind:.local,up:true,broadcast:true)
  check("P08 invalid mask",candidates([bad]).isEmpty)
  check("P09 /28 broadcast",a.destination==0xac140a0f)
  gate.foreground=false; check("P10 background",run() == .blocked && calls==0 && snapshots==0)
  gate=g; gate.consent=false; check("P11 no consent",run() == .blocked && calls==0)
  gate=g; gate.hostConfirmed=false; check("P12 host unknown",run() == .blocked && calls==0)
  gate=g; gate.signed = .unknown; check("P13 entitlement unknown",run() == .blocked && calls==0)
  gate=g; gate.signed = .denied; check("P14 entitlement absent",run() == .blocked && calls==0)
  gate=g; gate.permission = .unknown; check("P15 permission unknown",run() == .blocked && calls==0)
  gate=g; gate.permission = .denied; check("P16 permission denied",run() == .blocked && calls==0)
  gate=g; check("P17 synthetic bind outcome not RF",run() == .boundOnly && calls==1)
  check("P18 multicast selected",run(a,.multicast) == .boundOnly && calls==2)
  outcome=BindResult(code:13,stage:2); check("P19 native failure",run() == .bindFailed(outcome))
  outcome=BindResult(code:0,stage:4); check("P20 incomplete stage rejected",run() == .bindFailed(outcome))
  let count=calls; var i=0
  let drift=preflight(approval:g,selected:a,mode:.broadcast,snapshot:{i+=1;return .available(i==1 ? [a] : [b])},bind:{_,_ in calls+=1;return outcome})
  check("P21 context drift no bind",drift == .contextChanged && calls==count)
  check("P22 snapshot unavailable",preflight(approval:g,selected:nil,mode:.broadcast,snapshot:{.unavailable},bind:{_,_ in calls+=1;return outcome}) == .unavailable && calls==count)
  rows=[a,b];check("P23 ambiguous no bind",run() == .noSelection && calls==count)
  var nativeCount=99; var nativeRow=XPLRow(); var stage:Int32=99
  check("P24 native inventory disabled",xpl_snapshot(&nativeRow,1,&nativeCount) != 0 && nativeCount==0)
  check("P25 native bind disabled",xpl_preflight_bind(nativeRow,0,&stage) != 0 && stage==0)
  check("P26 signed evidence exact bundle",signingEvidence(expected:"com.nhattranlaz.xprinterhotspotlab",profileID:"TEAM.com.nhattranlaz.xprinterhotspotlab",appID:"TEAM.com.nhattranlaz.xprinterhotspotlab",profile:true,signature:true,independentlyChecked:true) == .verified)
  check("P27 profile only insufficient",signingEvidence(expected:"app",profileID:"TEAM.app",appID:"TEAM.app",profile:true,signature:nil,independentlyChecked:true) == .unknown)
  check("P28 mismatch blocked",signingEvidence(expected:"app",profileID:"TEAM.app",appID:"OTHER.app",profile:true,signature:true,independentlyChecked:true) == .denied)
  check("P29 unchecked input unknown",signingEvidence(expected:"app",profileID:"TEAM.app",appID:"TEAM.app",profile:true,signature:true,independentlyChecked:false) == .unknown)
  check("P30 explicit missing entitlement",signingEvidence(expected:"app",profileID:"TEAM.app",appID:"TEAM.app",profile:true,signature:false,independentlyChecked:true) == .denied)
  check("P31 malformed competing interface",choose([a,bad],nil)==nil)
  check("P32 raw conversion",Row(a.raw)==a)
  check("P33 disabled native wrapper",nativePreflight(approval:g,selected:a,mode:.broadcast) == .unavailable)
  var unresolved=g; unresolved.permission = .unknown
  check("P34 native wrapper blocked before inventory",nativePreflight(approval:unresolved,selected:a,mode:.broadcast) == .blocked)
  var order=0
  check("P35 snapshot set reorder accepted",preflight(approval:g,selected:a,mode:.broadcast,snapshot:{order+=1;return .available(order==1 ? [a,b] : [b,a])},bind:{_,_ in BindResult(code:0,stage:5)}) == .boundOnly)
  check("P36 wildcard profile rejected",signingEvidence(expected:"app",profileID:"TEAM.*",appID:"TEAM.app",profile:true,signature:true,independentlyChecked:true) == .denied)
  print("TOTAL \(n)/36")
 }
}
