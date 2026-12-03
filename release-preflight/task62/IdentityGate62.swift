import Foundation
@main struct IdentityGate62 {
    @MainActor static func main() throws {
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root); AppleDiscovery.fixture=nil }
        let row=Record(index:30,ip:"172.20.10.1",mask:"255.255.255.240",kind:.local,bound:true)
        let route=HostRoute(index:30,address:0xac140a01,mask:0xfffffff0)
        let iface=HostInterfaceRow(route:route,name:"synthetic",up:true,broadcast:true,excluded:false)
        let saved=parse("172.20.10.4")!, other=parse("172.20.10.11")!
        var failed=0
        for (label,prior,open) in [("unknown unique listener",nil,other),("saved IP unavailable; different listener",Optional(saved),other),("saved IP reused by different listener",Optional(saved),saved)] {
            Fixture51.root=root.appendingPathComponent(UUID().uuidString)
            let folder=Fixture51.root.appendingPathComponent("CleanDiscovery")
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            let store=ProfileStore(url:folder.appendingPathComponent("printer-profile.json"))
            if let prior { try store.save(Profile(host:prior,stableID:nil)) }
            AppleDiscovery.initialRecords=[row]; AppleDiscovery.clock=0
            Fixture51.host=ModelUDP51(.rows([iface]))
            let model=LabScreenModel(); model.foreground(true)
            let d=AppleDiscovery.fixture!; model.searchNetwork()
            precondition(d.launched.count==13)
            let requests=d.launched
            AppleDiscovery.clock=1000
            for q in requests { d.finish(q,q.ip==open ? .open : .timeout,route:q.ip==open) }
            model.refresh();model.refresh()
            precondition(model.machine.candidates==[open] && model.readyIP==nil)
            precondition(store.load()?.host==prior)
            if model.printer.jobs.isEmpty { print("PASS \(label): no job without identity") }
            else { failed+=1; print("FAIL \(label): \(model.printer.jobs.count) simulated job(s) without identity") }
        }
        print("IDENTITY GATE \(3-failed)/3 PASS; \(failed) FAIL")
        // Diagnostic must fail the release gate when an unverified listener receives a job.
        if failed>0 { exit(1) }
    }
}
