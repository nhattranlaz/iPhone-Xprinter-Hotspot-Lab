import Foundation
@main struct AdapterCases61 {
    @MainActor static func main() throws {
        var n=0
        func check(_ label:String,_ ok:Bool){precondition(ok,label);n+=1;print("PASS \(label)")}
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer{try? FileManager.default.removeItem(at:root)}
        let store=ProfileStore(url:root.appendingPathComponent("profile.json")), old=parse("172.20.10.4")!, actual=parse("172.20.10.11")!
        try store.save(Profile(host:old,stableID:nil))
        let row=Record(index:30,ip:"172.20.10.1",mask:"255.255.255.240",kind:.local,bound:true)
        var rows=[row], now=0, launched=[Request](), stopped=[Request]()
        let d=AdapterDriver(store:store,snapshot:{rows},clock:{now},launch:{launched.append($0)},stop:{stopped.append($0)})
        d.foreground(true)
        check("explicit scan accepted",d.search(authorized:true,interactive:true))
        check("saved first thirteen bounded",launched.count==13 && launched.first?.ip==old && launched.allSatisfy{$0.deadline==15000})
        let first=launched, epoch=d.machine.epoch, target=first.first{$0.ip==actual}!
        now=9000;d.finished(target,result:.open,route:true)
        check("no print during active probes",!d.provisioningIdle && !d.beginTrial(epoch:epoch,ip:actual))
        now=15000;for q in first where q.ip != actual{d.finished(q,result:.timeout,route:false)}
        check("all closed before trial",d.provisioningIdle && d.machine.state == .candidates && d.machine.candidates==[actual])
        check("one trial starts",d.beginTrial(epoch:epoch,ip:actual) && !d.beginTrial(epoch:epoch,ip:actual))
        check("no save on send without paper",!d.finishTrial(epoch:epoch,ip:actual,sent:true,paper:false) && store.load()?.host==old)
        check("confirmed paper saves target",d.finishTrial(epoch:epoch,ip:actual,sent:true,paper:true) && store.load()?.host==actual)
        launched=[];check("manual probe accepted",d.search(authorized:true,manualIP:format(actual),interactive:true) && launched.count==1)
        let manual=launched[0];now+=1;d.finished(manual,result:.open,route:true)
        check("manual ready same transport",d.machine.candidates==[actual] && d.provisioningIdle)
        launched=[];check("second explicit scan",d.search(authorized:true,interactive:true) && launched.count==13)
        let interrupted=launched;rows=[];d.tick();check("route loss cancels and no trial",stopped.count==13 && !d.beginTrial(epoch:d.machine.epoch,ip:actual))
        for q in interrupted {d.finished(q,result:.open,route:true)}
        check("stale callbacks do not produce candidate",d.machine.candidates.isEmpty && store.load()?.host==actual)
        rows=[row];launched=[];check("no arm on deferred generation",!d.search(authorized:true,interactive:true) && launched.isEmpty)
        now+=500;check("explicit new generation after cooldown",d.search(authorized:true,interactive:true) && launched.count==13)
        d.foreground(false);check("background stops without print",!d.provisioningIdle && !d.beginTrial(epoch:d.machine.epoch,ip:actual))
        print("TOTAL TASK61 ADAPTER \(n)/15");precondition(n==15)
    }
}
