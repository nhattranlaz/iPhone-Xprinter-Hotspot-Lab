import Foundation
@main struct AuthorizationCases63 {
    @MainActor static func main() throws {
        var n=0
        func check(_ label:String,_ ok:Bool){guard ok else{print("FAIL \(label)");exit(1)};n+=1;print("PASS \(label)")}
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer{AppleDiscovery.fixture=nil;try? FileManager.default.removeItem(at:root)}
        let row=Record(index:30,ip:"172.20.10.1",mask:"255.255.255.240",kind:.local,bound:true)
        let route=HostRoute(index:30,address:0xac140a01,mask:0xfffffff0)
        let iface=HostInterfaceRow(route:route,name:"synthetic",up:true,broadcast:true,excluded:false)
        let saved=parse("172.20.10.4")!, other=parse("172.20.10.11")!
        func make(_ prior:UInt32?=nil)throws->(LabScreenModel,AppleDiscovery,ProfileStore){
            Fixture51.root=root.appendingPathComponent(UUID().uuidString)
            let folder=Fixture51.root.appendingPathComponent("CleanDiscovery")
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            let store=ProfileStore(url:folder.appendingPathComponent("printer-profile.json"))
            if let prior{try store.save(Profile(host:prior,stableID:nil))}
            AppleDiscovery.initialRecords=[row]; AppleDiscovery.clock=0
            Fixture51.host=ModelUDP51(.rows([iface])); let m=LabScreenModel();m.foreground(true)
            return(m,AppleDiscovery.fixture!,store)
        }
        func finish(_ m:LabScreenModel,_ d:AppleDiscovery,_ ips:Set<UInt32>){let q=d.launched;AppleDiscovery.clock+=100;for r in q{d.finish(r,ips.contains(r.ip) ? .open : .timeout,route:ips.contains(r.ip))};m.refresh()}
        let (a,ad,as_)=try make(saved)
        check("saved IP is prefilled but not authorized",a.ipDraft==format(saved))
        a.reconnect();finish(a,ad,[saved]);check("prefilled reconnect sends no automatic job",a.printer.jobs.isEmpty && a.trial==nil && as_.load()?.host==saved)
        a.chooseIP(format(saved));a.reconnect();finish(a,ad,[saved]);check("explicit owner IP reconnect auto prints once",a.printer.jobs==[format(saved)] && a.trial?.ip==saved)
        a.refresh();a.printer.sent();a.printer.close();a.rejectPaper();a.refresh();check("rejected paper does not replay",a.printer.jobs.count==1 && a.trial==nil)
        a.reconnect();finish(a,ad,[saved]);check("authorization consumed before second reconnect",a.printer.jobs.count==1)
        let (b,bd,_)=try make();b.chooseIP(format(other));b.searchNetwork();finish(b,bd,[saved,other]);check("full scan never inherits typed authorization",b.printer.jobs.isEmpty && b.machine.candidates==[saved,other])
        b.chooseIP(format(other));b.reconnect();finish(b,bd,[other]);check("explicit candidate selection binds exact IP",b.printer.jobs==[format(other)])
        let (c,cd,_)=try make(saved);c.chooseIP(format(saved));c.foreground(false);c.foreground(true);c.reconnect();finish(c,cd,[saved]);check("background clears explicit authorization",c.printer.jobs.isEmpty)
        let (d,dd,_)=try make(saved);d.chooseIP("8.8.8.8");d.reconnect();check("out of subnet target blocked",dd.launched.isEmpty && d.printer.jobs.isEmpty)
        d.chooseIP(format(saved));d.reconnect();finish(d,dd,[]);check("failed attempt prints nothing",d.printer.jobs.isEmpty)
        d.reconnect();finish(d,dd,[saved]);check("failed attempt cannot transfer authorization",d.printer.jobs.isEmpty)
        let (e,ed,_)=try make();e.chooseIP(format(other));e.reconnect();e.cancel();finish(e,ed,[other]);check("cancel rejects stale successful callback",e.printer.jobs.isEmpty)
        let (f,fd,_)=try make(saved);f.chooseIP(format(saved));f.chooseIP("");f.reconnect();finish(f,fd,[saved]);check("empty edit cannot authorize saved fallback",f.printer.jobs.isEmpty)
        print("TOTAL AUTHORIZATION63 \(n)/13");precondition(n==13)
    }
}
