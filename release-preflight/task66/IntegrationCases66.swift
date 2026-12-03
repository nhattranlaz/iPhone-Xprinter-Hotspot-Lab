import Foundation
final class IntegrationMock66: DiagnosticUDP65 {
    var opens=0, finds=0, closes=0, packets=[HostPacket](), closeFails=false, sendFails=false
    func open(route:HostRoute)throws { opens+=1 }
    func find()throws { finds+=1; if sendFails { throw HostFailure.os("send",EIO) } }
    func receive()throws->HostPacket? { packets.isEmpty ? nil : packets.removeFirst() }
    func close()throws { closes+=1; if closeFails { throw HostFailure.close } }
}
@main struct IntegrationCases66 {
    @MainActor static func main() throws {
        var n=0
        func check(_ label:String,_ ok:Bool) { precondition(ok,label);n+=1;print("PASS \(label)") }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { Fixture51.owner?.cancel(); AppleDiscovery.fixture=nil;try? FileManager.default.removeItem(at:root) }
        let route=HostRoute(index:30,address:0xac140a01,mask:0xfffffff0)
        let iface=HostInterfaceRow(route:route,name:"synthetic",up:true,broadcast:true,excluded:false)
        let row=Record(index:30,ip:"172.20.10.1",mask:"255.255.255.240",kind:.local,bound:true)
        let ip=parse("172.20.10.11")!, saved=parse("172.20.10.4")!
        func packet()->HostPacket { HostPacket(bytes:Array("XP0001FOUND".utf8)+[2,1,2,3,4,5,0,0]+V1Wire.bytes(ip)+[255,255,255,240,172,20,10,1,0,0,1],source:ip,port:9000) }
        func make(_ enabled:Bool=true,_ prior:Bool=false)throws->(LabScreenModel,AppleDiscovery,ProfileStore,IntegrationMock66) {
            Fixture51.owner?.cancel();Fixture51.owner=nil;Fixture51.owners=0
            Fixture51.root=root.appendingPathComponent(UUID().uuidString)
            let folder=Fixture51.root.appendingPathComponent("CleanDiscovery")
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            let store=ProfileStore(url:folder.appendingPathComponent("printer-profile.json"))
            if prior { try store.save(Profile(host:saved,stableID:nil)) }
            AppleDiscovery.clock=0;AppleDiscovery.initialRecords=[row];Fixture51.host=ModelUDP51(.rows([iface]));WiFiKeychain44.writes=0
            let u=IntegrationMock66(),m=LabScreenModel(diagnosticTransport:enabled ? u : nil);m.foreground(true)
            return(m,AppleDiscovery.fixture!,store,u)
        }
        let (a,ad,_,au)=try make(false);a.searchNetwork()
        check("default locked path preserves TCP search",ad.launched.count==13 && au.opens==0)
        let (b,bd,bs,bu)=try make(true,true);b.searchNetwork()
        check("existing search routes to one diagnostic",bu.opens==1 && bu.finds==1 && bd.launched.isEmpty && b.experimentBusy)
        check("diagnostic does not provision or write Keychain",Fixture51.owners==0 && WiFiKeychain44.writes==0)
        b.searchNetwork();b.reconnect();b.testPrint(ip);b.submitProvision(ssid:"synthetic",password:"mockpass123")
        check("busy diagnostic excludes all overlapping operations",bu.finds==1 && bd.launched.isEmpty && b.printer.jobs.isEmpty && Fixture51.owners==0)
        bu.packets=[packet(),packet()];AppleDiscovery.clock=100;b.refresh()
        check("no candidate MAC log before close",!b.copiedLog().contains("02:01:02:03:04:05") && b.experimentBusy)
        AppleDiscovery.clock=3000;b.refresh()
        check("completion closes once and logs local IP MAC",bu.closes==1 && !b.experimentBusy && b.copiedLog().contains("172.20.10.11; MAC 02:01:02:03:04:05"))
        check("no persistence or draft replacement",bs.load()?.host==saved && b.ipDraft==format(saved) && b.readyIP==nil)
        check("no automatic print or TCP handoff",b.printer.jobs.isEmpty && bd.launched.isEmpty && b.trial==nil)
        let count=b.copiedLog();b.refresh();b.resumeSavedIfEligible();check("refresh never replays diagnostic",bu.finds==1 && b.copiedLog()==count && bd.launched.isEmpty)
        b.chooseIP(format(ip));b.reconnect();check("explicit IP reconnect still uses TCP",bd.launched.last?.ip==ip && bu.finds==1)
        bd.finish(bd.launched.last!,.open);b.refresh();check("explicit owner IP still prints once",b.printer.jobs==[format(ip)])
        let (c,cd,_,cu)=try make();c.searchNetwork();cu.packets=[packet()];c.refresh();c.foreground(false);c.foreground(true);c.refresh()
        check("background cancels without reply publication",cu.closes==1 && !c.experimentBusy && !c.copiedLog().contains("02:01:02:03:04:05") && cd.launched.isEmpty)
        let (d,dd,_,du)=try make();d.searchNetwork();du.packets=[packet()];d.refresh();dd.inventory=[];d.refresh()
        check("route drift closes and discards",du.closes==1 && d.copiedLog().contains("routeChanged") && !d.copiedLog().contains("02:01:02:03:04:05"))
        let (e,ed,_,eu)=try make();e.searchNetwork();eu.closeFails=true;AppleDiscovery.clock=3000;e.refresh();e.searchNetwork();e.reconnect()
        check("uncertain close blocks all work",e.operationsBlocked && eu.opens==1 && ed.launched.isEmpty && e.printer.jobs.isEmpty)
        let (f,fd,_,fu)=try make();fu.sendFails=true;f.searchNetwork();check("failed send closes without fallback",fu.closes==1 && fd.launched.isEmpty && !f.experimentBusy)
        let (g,gd,_,gu)=try make();gd.inventory=[];g.searchNetwork();check("missing scope no socket",gu.opens==0 && gd.launched.isEmpty)
        let (h,hd,_,hu)=try make();h.searchNetwork();h.cancelDiagnostic();h.refresh();check("inactive scene cancellation no handoff",hu.closes==1 && hd.launched.isEmpty && !h.experimentBusy)
        let (j,jd,_,ju)=try make();j.searchNetwork();jd.closureUncertain=true;j.refresh();check("TCP uncertain cancels diagnostic",ju.closes==1 && j.operationsBlocked && j.printer.jobs.isEmpty)
        print("TOTAL INTEGRATION66 \(n)/18");precondition(n==18)
    }
}
