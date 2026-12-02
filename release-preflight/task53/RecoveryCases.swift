import Foundation
@main struct RecoveryCases53 {
    static func main() throws {
        var n=0
        func check(_ label:String,_ ok:Bool) { precondition(ok,label); n+=1; print("PASS \(label)") }
        let row=Record(index:32,ip:"172.20.10.1",mask:"255.255.255.240",kind:.local,bound:true)
        let c=try resolve([row]).get(), old=parse("172.20.10.4")!, moved=parse("172.20.10.8")!
        let saved=Profile(host:old,stableID:nil)
        check("subnet thirteen peers",c.peers.count==13 && !c.peers.contains(c.source) && !c.peers.contains(c.broadcast))
        check("host down distinguished",ReconnectPolicy53.classify(EHOSTDOWN) == .unreachable)
        check("host unreachable distinguished",ReconnectPolicy53.classify(EHOSTUNREACH) == .unreachable)
        check("network down distinguished",ReconnectPolicy53.classify(ENETDOWN) == .unreachable && ReconnectPolicy53.classify(ENETUNREACH) == .unreachable)
        check("access error distinguished",ReconnectPolicy53.classify(EACCES) == .denied && ReconnectPolicy53.classify(EPERM) == .denied)
        check("refused and timeout distinguished",ReconnectPolicy53.classify(ECONNREFUSED) == .refused && ReconnectPolicy53.classify(ETIMEDOUT) == .timeout)
        func delay(_ code:Int32,_ attempts:Int,_ window:Int,_ now:Int,_ end:Int)->Int? { ReconnectPolicy53.retryDelay(result:ReconnectPolicy53.classify(code),code:code,attempts:attempts,window:window,now:now,deadline:end) }
        check("manual recovery delay",delay(EHOSTDOWN,1,15000,0,15000)==2500)
        check("manual six attempt cap",delay(EHOSTUNREACH,5,15000,10000,15000)==2500 && delay(EHOSTUNREACH,6,15000,12500,15000)==nil)
        check("search short bounded delay",delay(EHOSTDOWN,1,2000,0,2000)==500 && delay(EHOSTDOWN,3,2000,1000,2000)==nil)
        check("first search bounded delay",delay(EHOSTDOWN,3,5000,2000,5000)==1000 && delay(EHOSTDOWN,4,5000,3000,5000)==nil)
        check("no extension beyond deadline",delay(EHOSTDOWN,1,15000,12500,15000)==nil)
        check("no retry access or refusal",delay(EACCES,1,15000,0,15000)==nil && delay(ECONNREFUSED,1,15000,0,15000)==nil)
        check("unknown errors not retried",delay(EINVAL,1,15000,0,15000)==nil)
        check("early timeout may retry",delay(ETIMEDOUT,1,15000,1000,15000)==2500)
        var m=Machine(profile:saved)
        m.start(c,now:100,authorized:false,permissionSweep:true,target:old)
        let q=m.requests[0]
        check("saved or manual request fifteen seconds",q.deadline==15100 && q.ip==old && q.payload.isEmpty && m.total==1)
        m.complete(epoch:q.epoch,ip:q.ip,result:.unreachable,route:false,now:12000)
        check("unreachable is not permission denial",m.state == .permissionUnknown && m.profile==saved && m.handoff(now:12000)==nil)
        m.start(c,now:13000,authorized:false,permissionSweep:true)
        let first=m.requests[0]
        check("full search cached IP first",first.ip==old && first.deadline==18000 && m.total==13)
        m.complete(epoch:first.epoch,ip:first.ip,result:.unreachable,route:false,now:13100)
        check("unreachable advances search",m.requests.count==2 && m.state == .checkingPermission && m.requests[1].ip != old)
        check("small subnet longer probe",m.requests[1].deadline==15100)
        var time=13100
        while m.state == .checkingPermission {
            let next=m.requests.last!; time+=100
            m.complete(epoch:next.epoch,ip:next.ip,result:next.ip==moved ? .open : .unreachable,route:next.ip==moved,now:time)
        }
        for req in m.requests where m.active.contains(req.ip) { m.complete(epoch:req.epoch,ip:req.ip,result:.timeout,route:false,now:time+100) }
        check("changed IP found as candidate",m.state == .candidates && m.candidates==[moved] && m.profile==saved)
        check("candidate not auto-confirmed",m.handoff(now:time+100)==nil && !m.confirm(epoch:m.epoch,moved,paper:false,now:time+100))
        check("confirmed paper updates IP",m.confirm(epoch:m.epoch,moved,paper:true,now:time+100) && m.profile?.host==moved)
        var denied=Machine(profile:saved);denied.start(c,now:0,authorized:false,permissionSweep:true)
        let d=denied.requests[0];denied.complete(epoch:d.epoch,ip:d.ip,result:.denied,route:false,now:1)
        check("denial stops all probes",denied.state == .permissionRequired && denied.requests.count==1 && denied.active.isEmpty)
        var cancelled=Machine(profile:saved);cancelled.start(c,now:0,authorized:false,permissionSweep:true,target:old);let stale=cancelled.requests[0];cancelled.cancel();cancelled.complete(epoch:stale.epoch,ip:old,result:.open,route:true,now:1)
        check("cancel rejects late response",cancelled.state == .cancelled && cancelled.candidates.isEmpty && cancelled.profile==saved)
        var late=Machine(profile:saved);late.start(c,now:0,authorized:false,permissionSweep:true,target:old);let l=late.requests[0];late.complete(epoch:l.epoch,ip:old,result:.open,route:true,now:15000)
        check("deadline rejects late candidate",late.state == .permissionUnknown && late.candidates.isEmpty)
        var large=Machine(profile:nil);let big=try resolve([Record(index:7,ip:"192.168.1.1",mask:"255.255.255.0",kind:.local,bound:true)]).get();large.start(big,now:0,authorized:false,permissionSweep:true);let b=large.requests[0];large.complete(epoch:b.epoch,ip:b.ip,result:.timeout,route:false,now:5000)
        check("large subnet keeps bounded short probes",large.requests[1].deadline==5750 && large.total==253)
        var legacy=Machine(profile:saved);legacy.start(c,now:0,authorized:true)
        check("direct authorized legacy gate unchanged",legacy.requests[0].deadline==1500)
        print("TOTAL RECOVERY53 \(n)/27")
        precondition(n==27)
    }
}
