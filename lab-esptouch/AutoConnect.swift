import Foundation

// A caller may supply identity only from verified evidence of the *hosted* AP.
// Not the currently associated Wi-Fi, generic device name, or bridge MAC.
struct HostedIdentity {
 let host:TouchHost;let bssid:[UInt8];let ssid:String?
}
enum AutoConnectScan {case notStarted,running,candidate,none,uncertain}
enum AutoConnectDecision:Equatable {case discover,wait,confirmCandidate,retryDiscovery,versionUnknown,identityUnavailable,passwordOnly}
func autoConnectDecision(scan:AutoConnectScan,version:TouchVersion?,identity:HostedIdentity?,host:TouchHost?)->AutoConnectDecision {
 switch scan {
 case .notStarted:return .discover
 case .running:return .wait
 case .candidate:return .confirmCandidate
 case .uncertain:return .retryDiscovery
 case .none:break
 }
 guard let version else{return .versionUnknown}
 guard let host,host.destination != nil,let identity,identity.host==host,TouchEncoder.validMAC(identity.bssid) else{return .identityUnavailable}
 if version == .v1 {
  guard let ssid=identity.ssid,(1...32).contains(ssid.utf8.count),!ssid.utf8.contains(0) else{return .identityUnavailable}
 }
 return .passwordOnly
}
struct PreparedAutoTouch {let host:TouchHost;let plan:TouchPlan}
enum AutoConnectError:Error {case unavailable}
// Does not open a channel. The production transport must separately verify consent,
// foreground, signing, permission, and exact current route before opening/sending.
func makeAutoConnectPlan(scan:AutoConnectScan,version:TouchVersion?,identity:HostedIdentity?,host:TouchHost,password:String,portMark:Int=0,padding:()->UInt8={UInt8.random(in:0...127)}) throws -> PreparedAutoTouch {
 guard autoConnectDecision(scan:scan,version:version,identity:identity,host:host) == .passwordOnly,let version,let identity else{throw AutoConnectError.unavailable}
 let input=TouchInput(ssid:version == .v2 ? "" : (identity.ssid ?? ""),password:password,bssid:identity.bssid)
 let plan=try TouchEncoder.make(version,input,host:host,portMark:portMark,omitSSID:version == .v2,padding:padding)
 return PreparedAutoTouch(host:host,plan:plan)
}
