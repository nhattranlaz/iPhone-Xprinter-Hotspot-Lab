import Foundation

// No native I/O here. The owner of this flow supplies freshly verified route,
// permission/signing/foreground/consent, and discovery/print idleness each tick.
// The handoff callback must re-resolve Discovery context, never auto-print.
final class AutoConnectFlow {
 private let driver:TouchDriver
 private var active:TouchHost?
 init(driver:TouchDriver){self.driver=driver}
 func start(_ prepared:PreparedAutoTouch,current:TouchHost?,allowed:Bool,discoveryIdle:Bool,now:Int)->Bool {
  guard active==nil,driver.closed,allowed,discoveryIdle,current==prepared.host else{return false}
  guard driver.start(host:prepared.host,plan:prepared.plan,now:now,allowed:true) else{return false}
  active=prepared.host;return true
 }
 func tick(now:Int,current:TouchHost?,allowed:Bool,discoveryIdle:Bool,handoff:(TouchHost)->Bool)->TouchRunResult {
  guard let host=active else{return .stopped}
  let result=driver.tick(now:now,current:current,allowed:allowed && discoveryIdle)
  switch result {
  case .waiting,.sent:return result
  case .readyForDiscovery:
   active=nil
   guard driver.closed,allowed,discoveryIdle,current==host,handoff(host) else{return .stopped}
   return result
  case .stopped,.transportFailed:active=nil;return result
  }
 }
 func cancel()->TouchRunResult {
  guard active != nil else{return .stopped}
  active=nil;return driver.cancel()
 }
}
