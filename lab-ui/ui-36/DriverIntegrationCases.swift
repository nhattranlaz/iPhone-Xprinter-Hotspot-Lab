import Foundation
@main struct DriverIntegrationCases36 {
    @MainActor static func main() throws {
        var n=0
        func check(_ label:String,_ pass:Bool) { guard pass else { print("FAIL \(label)"); exit(1) }; n+=1; print("PASS \(label)") }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let store=ProfileStore(url:root.appendingPathComponent("profile.json"))
        let ip=parse("192.168.1.2")!, row=Record(index:7,ip:"192.168.1.1",mask:"255.255.255.252",kind:.local,bound:true)
        let other=Record(index:8,ip:"192.168.2.1",mask:"255.255.255.252",kind:.local,bound:true)
        var records=[row], now=0, launched:[Request]=[], stopped:[Request]=[]
        var gate=RuntimeOwnership34(), lifecycle=PrintLifecycle35()
        let d=AdapterDriver(store:store,snapshot:{records},clock:{now},launch:{launched.append($0)},stop:{stopped.append($0)})
        d.foreground(true); gate.setForeground(true)
        check("no profile no resume",!d.resumeSavedCandidate() && launched.isEmpty)
        check("explicit scan owns",gate.beginDiscovery(drained:d.provisioningIdle))
        check("scan accepted",d.search(authorized:true))
        let q=launched.last!
        check("TCP probe no payload",q.ip==ip && q.payload.isEmpty && q.port==9100)
        check("cannot print while probe open",!gate.beginPrint(drained:d.provisioningIdle))
        d.finished(q,result:.open,route:true); gate.finishDiscovery(drained:d.provisioningIdle)
        check("candidate not identity",d.state == .candidates && d.handoff()==nil && store.load()==nil)
        check("print owner",gate.beginPrint(drained:d.provisioningIdle))
        let epoch=d.machine.epoch
        check("trial acquired",d.beginTrial(epoch:epoch,ip:ip))
        let job=lifecycle.begin(print:true)!
        check("single send",lifecycle.ready(job) == .send && lifecycle.ready(job) == .none)
        check("send waits close",lifecycle.sent(job,success:true) == .cancel && lifecycle.active && !d.provisioningIdle)
        check("no LAN while print",!gate.beginDiscovery(drained:d.provisioningIdle))
        check("close callback",lifecycle.closed(job) == .closed(.sent))
        check("paper required",!d.finishTrial(epoch:epoch,ip:ip,sent:true,paper:false) && store.load()==nil)
        check("paper saves profile",d.finishTrial(epoch:epoch,ip:ip,sent:true,paper:true) && store.load()?.host==ip)
        gate.finishPrint(closed:true)
        check("ready and drained",d.handoff()==ip && d.provisioningIdle && gate.idle)
        check("fresh ready reprint",gate.beginPrint(drained:d.provisioningIdle) && d.beginTrial(epoch:epoch,ip:ip))
        let job2=lifecycle.begin(print:true)!
        check("stale close ignored",lifecycle.closed(job) == .none)
        _=lifecycle.ready(job2); _=lifecycle.sent(job2,success:true)
        check("reprint closure",lifecycle.closed(job2) == .closed(.sent))
        check("reprint paper keeps profile",d.finishTrial(epoch:epoch,ip:ip,sent:true,paper:true) && d.handoff()==ip)
        gate.finishPrint(closed:true)
        now=30001
        check("expired lease blocks reprint",!d.beginTrial(epoch:epoch,ip:ip))
        let e=AdapterDriver(store:store,snapshot:{records},clock:{now},launch:{launched.append($0)},stop:{stopped.append($0)})
        check("startup profile not proof",e.handoff()==nil && !e.canResumeSavedCandidate)
        e.foreground(true); records=[]
        check("empty inventory no probe",!e.resumeSavedCandidate())
        records=[row,other]
        check("ambiguous route no probe",!e.resumeSavedCandidate())
        records=[other]
        check("saved IP outside scope no probe",!e.resumeSavedCandidate())
        records=[row]; let old=launched.count
        check("verified context permits cached probe",e.canResumeSavedCandidate && e.resumeSavedCandidate())
        let cached=launched.last!
        check("only saved IP probed",launched.count==old+1 && cached.ip==ip && cached.payload.isEmpty)
        e.finished(cached,result:.open,route:true)
        check("cached result still candidate",e.state == .candidates && e.handoff()==nil)
        e.pathChanged(); now+=500; e.tick()
        check("path change no automatic replay",launched.count==old+1 && e.handoff()==nil)
        check("manual scan still available",e.search(authorized:true))
        let m=launched.last!; e.finished(m,result:.open,route:true)
        let ep=e.machine.epoch
        check("new trial",e.beginTrial(epoch:ep,ip:ip))
        e.abortTrialAfterClose(epoch:ep,ip:ip)
        check("aborted closed trial releases",e.provisioningIdle && e.state == .cancelled && store.load()?.host==ip)
        let before=launched.count; e.pathChanged(); now+=500; e.tick()
        check("no reconnect after abort",launched.count==before)
        check("startup probe cannot repeat in same owner",!e.resumeSavedCandidate())
        let f=AdapterDriver(store:store,snapshot:{records},clock:{now},launch:{launched.append($0)},stop:{stopped.append($0)})
        f.foreground(true)
        check("new process may probe saved IP once",f.resumeSavedCandidate())
        let pending=launched.last!; f.pathChanged(); now+=500; f.tick()
        check("outstanding close blocks new operation",!f.provisioningIdle && stopped.contains(pending))
        f.finished(pending,result:.open,route:true)
        check("stale result never confirms",f.handoff()==nil && f.provisioningIdle)
        f.suspendNewOperations()
        check("quarantine blocks saved and manual",!f.resumeSavedCandidate() && !f.search(authorized:true))
        let g=AdapterDriver(store:store,snapshot:{records},clock:{now},launch:{launched.append($0)},stop:{stopped.append($0)})
        g.foreground(true)
        check("startup probe accepted before permission result",g.resumeSavedCandidate())
        let denied=launched.last!; g.finished(denied,result:.denied,route:false)
        let deniedCount=launched.count; g.pathChanged(); now+=500; g.tick()
        check("denied startup never retries",launched.count==deniedCount && !g.resumeSavedCandidate())
        check("unresolved without pending work does not block",g.state == .resolving && !g.hasDiscoveryWork)
        check("explicit scan can start after denied path change",g.search(authorized:true) && g.hasDiscoveryWork)
        let last=launched.last!; g.cancel()
        check("cancel retains busy until real close",g.hasDiscoveryWork && stopped.contains(last))
        g.finished(last,result:.timeout,route:false)
        check("closed cancelled probe clears busy",!g.hasDiscoveryWork && g.provisioningIdle)
        print("TOTAL \(n)/43")
    }
}
