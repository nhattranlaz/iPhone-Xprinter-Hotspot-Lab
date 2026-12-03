import Foundation
@main struct Cases61 {
    static func main() throws {
        var n=0
        func check(_ label:String,_ ok:Bool) { precondition(ok,label); n+=1; print("PASS \(label)") }
        let row=Record(index:30,ip:"172.20.10.1",mask:"255.255.255.240",kind:.local,bound:true)
        let c=try resolve([row]).get(), old=parse("172.20.10.4")!, actual=parse("172.20.10.11")!
        let saved=Profile(host:old,stableID:nil)
        var m=Machine(profile:saved)
        m.start(c,now:0,authorized:false,permissionSweep:true,interactive:true)
        let req=m.requests
        check("all thirteen scoped once",req.count==13 && Set(req.map(\.ip))==Set(c.peers))
        check("saved IP scheduled first",req.first?.ip==old)
        check("direct window reused",req.allSatisfy{$0.deadline==15000 && $0.payload.isEmpty && $0.port==9100 && $0.index==30})
        let target=req.first{$0.ip==actual}!
        for q in req where q.ip != actual { m.complete(epoch:q.epoch,ip:q.ip,result:.timeout,route:false,now:2500) }
        check("other timeouts do not erase pending target",m.state == .checkingPermission && m.active==[actual])
        m.complete(epoch:target.epoch,ip:actual,result:.open,route:true,now:9000)
        check("late relative to old two-second window found",m.state == .candidates && m.candidates==[actual] && m.examined==13)
        check("no identity or persistence from TCP",m.profile==saved && m.handoff(now:9000)==nil)
        var intent=AutoPrintIntent61();intent.arm(m.epoch)
        check("wait for closure",intent.consume(epoch:m.epoch,state:m.state,candidates:m.candidates,drained:false,foreground:true)==nil)
        check("one explicit print",intent.consume(epoch:m.epoch,state:m.state,candidates:m.candidates,drained:true,foreground:true)==actual)
        check("no duplicate on refresh",intent.consume(epoch:m.epoch,state:m.state,candidates:m.candidates,drained:true,foreground:true)==nil)
        check("paper confirms new IP",m.confirm(epoch:m.epoch,actual,paper:true,now:9001) && m.profile?.host==actual)
        var fast=Machine(profile:nil);fast.start(c,now:0,authorized:false,permissionSweep:true,interactive:true)
        let fq=fast.requests.first{$0.ip==actual}!
        fast.complete(epoch:fq.epoch,ip:fq.ip,result:.open,route:true,now:0)
        for q in fast.requests where q.ip != actual { fast.complete(epoch:q.epoch,ip:q.ip,result:.timeout,route:false,now:15000) }
        check("early ready survives other deadline closures",fast.state == .candidates && fast.candidates==[actual])
        var multiple=Machine(profile:saved);multiple.start(c,now:0,authorized:false,permissionSweep:true,interactive:true)
        for q in multiple.requests { let open=q.ip==old || q.ip==actual; multiple.complete(epoch:q.epoch,ip:q.ip,result:open ? .open : .timeout,route:open,now:1000) }
        intent.arm(multiple.epoch)
        check("multiple candidates never auto print",multiple.candidates.count==2 && intent.consume(epoch:multiple.epoch,state:multiple.state,candidates:multiple.candidates,drained:true,foreground:true)==nil)
        check("ambiguity consumes intent",intent.consume(epoch:multiple.epoch,state:.candidates,candidates:[old],drained:true,foreground:true)==nil)
        var none=Machine(profile:saved);none.start(c,now:0,authorized:false,permissionSweep:true,interactive:true)
        for q in none.requests {none.complete(epoch:q.epoch,ip:q.ip,result:.timeout,route:false,now:15000)}
        check("no route not denial",none.state == .permissionUnknown && none.profile==saved)
        var denied=Machine(profile:nil);denied.start(c,now:0,authorized:false,permissionSweep:true,interactive:true)
        let dq=denied.requests[0];denied.complete(epoch:dq.epoch,ip:dq.ip,result:.denied,route:false,now:1)
        check("denial cancels other twelve",denied.state == .permissionRequired && denied.cancellations.count==12 && denied.active.isEmpty)
        var drift=Machine(profile:nil);drift.start(c,now:0,authorized:false,permissionSweep:true,interactive:true)
        intent.arm(drift.epoch);let stale=drift.requests[0];drift.networkChanged(now:1);drift.complete(epoch:stale.epoch,ip:stale.ip,result:.open,route:true,now:2)
        check("route drift invalidates intent",intent.consume(epoch:drift.epoch,state:drift.state,candidates:drift.candidates,drained:true,foreground:true)==nil)
        intent.arm(9);check("background cancels",intent.consume(epoch:9,state:.candidates,candidates:[actual],drained:true,foreground:false)==nil)
        check("foreground cannot replay",intent.consume(epoch:9,state:.candidates,candidates:[actual],drained:true,foreground:true)==nil)
        check("startup unarmed",AutoPrintIntent61Test.unarmed(actual))
        intent.arm(10);check("searching never prints",intent.consume(epoch:10,state:.searching,candidates:[actual],drained:true,foreground:true)==nil)
        check("cancel terminal clears",intent.consume(epoch:10,state:.cancelled,candidates:[],drained:true,foreground:true)==nil && intent.consume(epoch:10,state:.candidates,candidates:[actual],drained:true,foreground:true)==nil)
        var manual=Machine(profile:nil);manual.start(c,now:0,authorized:false,permissionSweep:true,target:actual,interactive:true)
        check("manual stays single target",manual.requests.count==1 && manual.requests[0].deadline==15000)
        var legacy=Machine(profile:saved);legacy.start(c,now:0,authorized:false,permissionSweep:true)
        check("legacy permission sweep unchanged",legacy.requests.count==1 && legacy.requests[0].deadline==5000)
        let big=try resolve([Record(index:7,ip:"192.168.1.1",mask:"255.255.255.0",kind:.local,bound:true)]).get()
        var wide=Machine(profile:nil);wide.start(big,now:0,authorized:false,permissionSweep:true,interactive:true)
        check("wide scope retains prior bound",wide.requests.count==1 && wide.requests[0].deadline==5000 && wide.total==253)
        var cap=Machine(profile:nil);cap.start(c,now:0,authorized:false,permissionSweep:true,interactive:true);cap.tick(30000)
        check("existing global cap",cap.state == .permissionUnknown && cap.cancellations.count==13)
        print("TOTAL TASK61 CORE \(n)/25");precondition(n==25)
    }
}
private enum AutoPrintIntent61Test {
    static func unarmed(_ ip:UInt32)->Bool { var intent=AutoPrintIntent61();return intent.consume(epoch:1,state:.candidates,candidates:[ip],drained:true,foreground:true)==nil }
}
