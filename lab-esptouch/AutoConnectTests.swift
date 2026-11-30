import Foundation
@main struct AutoConnectTests {
 static func main() throws {
  var count=0
  func check(_ name:String,_ ok:Bool) { guard ok else { print("FAIL \(name)");exit(1) };count+=1;print("PASS \(name)") }
  let host=TouchHost(index:7,ip:0xac140a01,mask:0xfffffff0)
  let mac:[UInt8]=[2,1,2,3,4,5]
  let empty=TouchInput(ssid:"",password:"testpass",bssid:mac)
  check("legacy default rejects empty SSID",(try? TouchEncoder.make(.v2,empty,host:host)) == nil)
  check("explicit V2 omission",(try? TouchEncoder.make(.v2,empty,host:host,omitSSID:true,padding:{0})) != nil)
  let plan=try TouchEncoder.make(.v2,empty,host:host,portMark:2,omitSSID:true,padding:{0})
  check("V2 empty SSID synchronization",Array(plan.data.prefix(4)) == [1048,1074,1048,1074])
  check("V2 empty SSID no SSID block",plan.data.count==34)
  check("V2 explicit response port",plan.listenPort==38266)
  check("V1 empty SSID rejected",(try? TouchEncoder.make(.v1,empty,host:host,omitSSID:true))==nil)
  check("omit mode does not accept nonempty SSID",(try? TouchEncoder.make(.v2,TouchInput(ssid:"Other",password:"testpass",bssid:mac),host:host,omitSSID:true))==nil)
  check("no fabricated BSSID",(try? TouchEncoder.make(.v2,TouchInput(ssid:"",password:"testpass",bssid:[]),host:host,omitSSID:true))==nil)
  check("zero BSSID blocked",(try? TouchEncoder.make(.v2,TouchInput(ssid:"",password:"testpass",bssid:[0,0,0,0,0,0]),host:host,omitSSID:true))==nil)
  check("discovery first",autoConnectDecision(scan:.notStarted,version:nil,identity:nil,host:host) == .discover)
  check("wait for scan",autoConnectDecision(scan:.running,version:nil,identity:nil,host:host) == .wait)
  check("existing candidate no credentials",autoConnectDecision(scan:.candidate,version:nil,identity:nil,host:host) == .confirmCandidate)
  check("incomplete search not empty",autoConnectDecision(scan:.uncertain,version:.v2,identity:nil,host:host) == .retryDiscovery)
  check("no candidate unknown version",autoConnectDecision(scan:.none,version:nil,identity:nil,host:host) == .versionUnknown)
  check("V2 needs actual BSSID",autoConnectDecision(scan:.none,version:.v2,identity:nil,host:host) == .identityUnavailable)
  let identity=HostedIdentity(host:host,bssid:mac,ssid:nil)
  check("V2 only password",autoConnectDecision(scan:.none,version:.v2,identity:identity,host:host) == .passwordOnly)
  check("V1 needs verified SSID",autoConnectDecision(scan:.none,version:.v1,identity:identity,host:host) == .identityUnavailable)
  let other=TouchHost(index:8,ip:host.ip,mask:host.mask)
  check("stale identity blocked",autoConnectDecision(scan:.none,version:.v2,identity:identity,host:other) == .identityUnavailable)
  let named=HostedIdentity(host:host,bssid:mac,ssid:"Lab")
  check("V1 known identity password only",autoConnectDecision(scan:.none,version:.v1,identity:named,host:host) == .passwordOnly)
  check("no generic iPhone name used",autoConnectDecision(scan:.none,version:.v1,identity:HostedIdentity(host:host,bssid:mac,ssid:nil),host:host) == .identityUnavailable)
  let prepared=try makeAutoConnectPlan(scan:.none,version:.v2,identity:identity,host:host,password:"testpass",padding:{0})
  check("plan bound to host",prepared.host==host && prepared.plan.data.count==34)
  check("candidate never provisioned",(try? makeAutoConnectPlan(scan:.candidate,version:.v2,identity:identity,host:host,password:"testpass"))==nil)
  check("unknown identity no encoding",(try? makeAutoConnectPlan(scan:.none,version:.v2,identity:nil,host:host,password:"testpass"))==nil)
  check("missing version no encoding",(try? makeAutoConnectPlan(scan:.none,version:nil,identity:identity,host:host,password:"testpass"))==nil)
  check("unverified empty BSSID rejected",autoConnectDecision(scan:.none,version:.v2,identity:HostedIdentity(host:host,bssid:[],ssid:nil),host:host) == .identityUnavailable)
  check("V2 no SSID full reference vector",plan.data == [1048, 1074, 1048, 1074, 67, 193, 325, 465, 579, 705, 837, 960, 128, 128, 128, 89, 200, 372, 448, 622, 767, 895, 987, 129, 129, 129, 112, 240, 320, 448, 624, 752, 880, 994])
  print("TOTAL \(count)/26")
 }
}
