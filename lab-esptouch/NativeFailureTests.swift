import Foundation
final class FailureChannel: TouchChannel {
    var ports: [UInt16] = [], errors: [Int32] = [], sent = 0, closes = 0
    var lastError: Int32?, receiveError: Int32?, closeOK = true
    var closureUncertain = false
    func open(host: TouchHost, port: UInt16) -> Bool {
        ports.append(port)
        let code = errors.isEmpty ? 0 : errors.removeFirst()
        lastError = code == 0 ? nil : code
        return code == 0
    }
    func broadcast(length: Int, fill: UInt8) -> Bool { sent += 1; lastError = nil; return true }
    func receive() -> TouchDatagram? { lastError = receiveError; return nil }
    func reply(to: TouchDatagram) -> Bool { false }
    func close() -> Bool { closes += 1; return closeOK }
}
@main struct NativeFailureTests {
 static func main() {
    var count=0
    func check(_ name:String,_ value:Bool) { guard value else { print("FAIL \(name)"); exit(1) }; count+=1; print("PASS \(name)") }
    let host=TouchHost(index:7,ip:0xac140a01,mask:0xfffffff0)
    let gate=ExperimentGate(released:true,foreground:true,consent:true,hostConfirmed:true,signed:.verified,permission:.verified)
    let c=FailureChannel(),s=PasswordExperimentSession(channel:c)
    var handoffs=0
    func start()->Bool { s.start(password:"testpass",host:host,gate:gate,discoveryIdle:true,now:0) }
    func tick(_ now:Int)->TouchRunResult { s.tick(now:now,host:host,gate:gate,discoveryIdle:true,handoff:{_ in handoffs+=1;return true}) }
    c.errors=[EADDRINUSE,EADDRINUSE,0]
    check("busy port fallback only before send",start() && c.ports==[18266,28266,38266] && c.sent==0)
    check("send begins after open",tick(0) == .sent && c.sent==1)
    check("empty receive continues",tick(1) == .waiting && c.closes==0)
    c.receiveError=EIO
    check("fatal receive closes without Discovery",tick(2) == .transportFailed && c.closes==1 && handoffs==0 && !s.blocksDiscovery)
    c.receiveError=nil;c.ports=[];c.errors=[EACCES]
    check("permission failure never retries",!start() && c.ports==[18266])
    c.ports=[];c.errors=Array(repeating:EADDRINUSE,count:4)
    check("all busy bounded to four ports",!start() && c.ports==[18266,28266,38266,48266])
    c.errors=[];c.ports=[]
    check("explicit fresh start",start() && c.ports==[18266])
    _=tick(0);c.receiveError=EIO;c.closeOK=false
    check("fatal receive plus failed close locks",tick(1) == .transportFailed && s.blocksDiscovery && handoffs==0)
    check("uncertain close blocks new start",!start())
    let uncertain=FailureChannel(), locked=PasswordExperimentSession(channel:uncertain)
    uncertain.errors=[EADDRINUSE];uncertain.closureUncertain=true
    check("uncertain failed open blocks fallback",!locked.start(password:"testpass",host:host,gate:gate,discoveryIdle:true,now:0) && uncertain.ports==[18266] && locked.blocksDiscovery)
    check("release lock preserved",!ExperimentRelease.enabled)
    print("TOTAL \(count)/11")
 }
}
