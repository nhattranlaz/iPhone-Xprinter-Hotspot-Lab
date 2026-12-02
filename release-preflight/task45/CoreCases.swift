import Foundation
@main struct CoreCases45 {
    @MainActor static func main() throws {
        var n=0
        func check(_ label:String,_ ok:Bool) { guard ok else { print("FAIL \(label)"); exit(1) }; n+=1; print("PASS \(label)") }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let store=ProfileStore(url:root.appendingPathComponent("profile.json"))
        let first=parse("192.168.42.2")!, second=parse("192.168.42.3")!
        let row=Record(index:11,ip:"192.168.42.1",mask:"255.255.255.248",kind:.local,bound:true)
        let other=Record(index:12,ip:"192.168.43.1",mask:"255.255.255.248",kind:.local,bound:true)
        var rows=[row], now=0, launched:[Request]=[], stopped:[Request]=[]
        let log=ConnectionLog44(limit:240)
        var gate=RuntimeOwnership34()
        func driver() -> AdapterDriver {
            AdapterDriver(store:store,snapshot:{rows},clock:{now},launch:{launched.append($0)},stop:{stopped.append($0)})
        }
        let d=driver(); d.foreground(true); gate.setForeground(true)
        check("empty profile no startup probe",store.load()==nil && !d.canResumeSavedCandidate && launched.isEmpty)
        check("missing IP prompts search",ConnectionPolicy44.reconnectTarget(draft:"",saved:nil)==nil)
        check("manual IP overrides saved",ConnectionPolicy44.reconnectTarget(draft:format(second),saved:format(first))==format(second))
        check("reject nonlocal manual IP",!d.search(authorized:true,manualIP:"8.8.8.8") && launched.isEmpty)
        check("manual reconnect owns TCP",gate.beginDiscovery(drained:d.provisioningIdle) && d.search(authorized:true,manualIP:format(first)))
        check("exact manual target no payload",launched.count==1 && launched.last?.ip==first && launched.last?.payload.isEmpty==true)
        check("TCP blocks UDP and print",gate.beginProvision(drained:d.provisioningIdle)==nil && !gate.beginPrint(drained:d.provisioningIdle))
        d.finished(launched.last!,result:.open,route:true); gate.finishDiscovery(drained:d.provisioningIdle)
        check("TCP open is only candidate",d.state == .candidates && d.handoff()==nil && store.load()==nil)
        check("unique IP prefill",ConnectionPolicy44.candidateDraft(d.machine.candidates)==first)
        check("print requires selected candidate",ConnectionPolicy44.printTarget(draft:nil,ready:nil,candidates:d.machine.candidates)==nil)
        check("explicit trial starts",gate.beginPrint(drained:d.provisioningIdle) && d.beginTrial(epoch:d.machine.epoch,ip:first))
        let ep=d.machine.epoch
        check("no save before paper",!d.finishTrial(epoch:ep,ip:first,sent:true,paper:false) && store.load()==nil)
        check("paper saves first IP",d.finishTrial(epoch:ep,ip:first,sent:true,paper:true) && store.load()?.host==first)
        gate.finishPrint(closed:true)
        check("live lease distinct from profile",d.handoff()==first && gate.idle)
        let e=driver(); e.foreground(true)
        check("new driver restores saved IP not ready",e.machine.profile?.host==first && e.handoff()==nil)
        check("restored IP fallback",ConnectionPolicy44.reconnectTarget(draft:"",saved:store.load().map{format($0.host)})==format(first))
        let start=launched.count
        check("saved probe one target",e.resumeSavedCandidate() && launched.count==start+1 && launched.last?.ip==first)
        e.finished(launched.last!,result:.timeout,route:false)
        check("failed probe preserves saved IP",store.load()?.host==first && e.handoff()==nil)
        check("no same foreground repeat",!e.resumeSavedCandidate())
        e.foreground(false); e.foreground(true)
        check("genuine return rearms saved probe",e.canResumeSavedCandidate && e.resumeSavedCandidate())
        e.finished(launched.last!,result:.open,route:true)
        check("return candidate not automatic print",e.state == .candidates && e.handoff()==nil)
        let before=launched.count
        check("independent search starts without password",e.search(authorized:true) && launched.count==before+1)
        // The driver begins with saved IP, then scans the bounded subnet after an observed TCP result.
        var cursor=before
        while cursor<launched.count {
            let q=launched[cursor]; cursor+=1
            e.finished(q,result:(q.ip==first || q.ip==second) ? .open : .refused,route:true)
        }
        check("scan stays within dynamic subnet",Array(launched[before...]).allSatisfy{(try! resolve(rows).get()).peers.contains($0.ip)})
        check("multiple candidates require selection",e.machine.candidates==[first,second] && ConnectionPolicy44.candidateDraft(e.machine.candidates)==nil)
        check("chosen candidate eligible",ConnectionPolicy44.printTarget(draft:second,ready:nil,candidates:e.machine.candidates)==second)
        check("second trial can start",e.beginTrial(epoch:e.machine.epoch,ip:second))
        let ep2=e.machine.epoch
        e.abortTrialAfterClose(epoch:ep2,ip:second)
        check("aborted confirmation preserves old IP",store.load()?.host==first)
        check("reconnect new candidate explicitly",e.search(authorized:true,manualIP:format(second)))
        e.finished(launched.last!,result:.open,route:true)
        check("new candidate not saved before print",store.load()?.host==first && e.beginTrial(epoch:e.machine.epoch,ip:second))
        check("confirmed new IP replaces old",e.finishTrial(epoch:e.machine.epoch,ip:second,sent:true,paper:true) && store.load()?.host==second)
        check("restart restores new IP",driver().machine.profile?.host==second)
        rows=[row,other]; let count=launched.count
        check("ambiguous routes fail closed",!e.search(authorized:true) && launched.count==count && store.load()?.host==second)
        rows=[row]; now+=500
        check("permission denial test starts",e.search(authorized:true,manualIP:format(second)))
        e.finished(launched.last!,result:.denied,route:false)
        check("denial preserves profile",e.state == .permissionRequired && store.load()?.host==second)
        let token=gate.beginProvision(drained:e.provisioningIdle)!
        check("provision owns exclusively",gate.provisionBusy && !gate.beginDiscovery(drained:true))
        gate.endProvision(token,terminal:.sentWithoutAck,closed:true)
        check("sent timeout allows one discovery handoff",gate.takeHandoff(token,routeVerified:true,drained:true) && !gate.takeHandoff(token,routeVerified:true,drained:true))
        gate.finishDiscovery(drained:true)
        let t2=gate.beginProvision(drained:true)!
        gate.endProvision(t2,terminal:.closeUncertain,closed:false)
        check("uncertain UDP closure blocks TCP",gate.phase == .quarantined && !gate.beginDiscovery(drained:true))
        log.add(.info,"UDP accepted count: 1; RF unknown"); log.add(.failure,"ACK timeout")
        check("log distinguishes acceptance and timeout",log.copyText().contains("RF unknown") && log.copyText().contains("[ERROR] ACK timeout"))
        for i in 0..<300 { log.add(.info,"probe \(i)") }
        check("bounded log copy",log.entries.count==240 && log.copyText().split(separator:"\n").count==240)
        print("TOTAL CORE45 \(n)/39")
        precondition(n==39)
    }
}
