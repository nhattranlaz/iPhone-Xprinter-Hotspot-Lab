import Foundation
@main struct HostCases37 {
    @MainActor static func main() throws {
        var n=0
        func check(_ name:String,_ ok:Bool) { guard ok else { print("FAIL \(name)"); exit(1) }; n+=1; print("PASS \(name)") }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { ProvisionFixture37.owner=nil; AppleDiscovery.fixture=nil; try? FileManager.default.removeItem(at:root) }
        let route=HostRoute(index:7,address:0xc0a80101,mask:0xfffffffc)
        let row=Record(index:7,ip:"192.168.1.1",mask:"255.255.255.252",kind:.local,bound:true)
        let iface=HostInterfaceRow(route:route,name:"synthetic",up:true,broadcast:true,excluded:false)
        let peer=HostPacket(bytes:[1,2,1,2,3,4,5],source:0xc0a80102,port:7002)
        var inventory:HostInventory = .rows([iface]), clock:Int64=0, pulse:TestPulse37?
        var serial=0
        func make(_ rows:[Record]) -> (LabScreenModel,AppleDiscovery,MemoryUDP37) {
            serial+=1; AppleDiscovery.testStore=ProfileStore(url:root.appendingPathComponent("profile-\(serial).json"))
            AppleDiscovery.initialRecords=rows; AppleDiscovery.clock=0; clock=0; pulse=nil; inventory = .rows([iface])
            let udp=MemoryUDP37()
            ProvisionFixture37.owner=HostRouteOwner(udp:udp,inventory:{inventory},clock:{clock},schedule:{step in let p=TestPulse37(step); pulse=p; return p})
            ProvisionFixture37.release=true; ProvisionFixture37.target=route; ProvisionFixture37.mode=VerifiedProvisionMode33(version:.v2,identity:.omittedV2Candidate)
            let model=LabScreenModel(); model.foreground(true); return (model,AppleDiscovery.fixture!,udp)
        }
        func start(_ model:LabScreenModel) { model.submitProvision(ssid:"LabNet",password:"testpass") }
        func ack(_ udp:MemoryUDP37) { clock=300; _=pulse?.fire(); udp.packets=[peer]; clock=301; _=pulse?.fire() }
        let (m,d,u)=make([row]); ProvisionFixture37.release=false; start(m)
        check("mock release gate blocks",u.opens==0 && !m.experimentBusy)
        ProvisionFixture37.release=true; ProvisionFixture37.target=nil; start(m)
        check("missing target blocks",u.opens==0)
        ProvisionFixture37.target=route; ProvisionFixture37.mode=nil; start(m)
        check("missing mode blocks",u.opens==0)
        ProvisionFixture37.mode=VerifiedProvisionMode33(version:.v2,identity:.omittedV2Candidate); start(m)
        check("mock start without prior scan",u.opens==1 && d.launched.isEmpty && m.experimentBusy)
        m.search(selection:nil); m.testPrint(peer.source); start(m)
        check("UDP owns session",u.opens==1 && d.launched.isEmpty && m.printer.jobs.isEmpty)
        ack(u); m.refresh()
        check("closed ACK hands off exactly once",u.closes==1 && d.launched.count==1 && !m.experimentBusy && m.discoveryBusy)
        m.refresh(); check("no duplicate handoff",d.launched.count==1 && m.readyIP==nil && m.printer.jobs.isEmpty)
        d.finish(d.launched[0],.open); m.refresh()
        check("handoff candidate not identity",m.machine.state == .candidates && m.readyIP==nil)
        let (a,ad,au)=make([]); start(a)
        check("no Discovery context does not block mock sender",au.opens==1 && a.experimentBusy)
        ack(au); a.refresh()
        check("missing LAN context blocks handoff",au.closes==1 && ad.launched.isEmpty && !a.experimentBusy)
        let (b,bd,bu)=make([row]); start(b); clock=300; _=pulse?.fire(); inventory = .rows([]); clock=301; _=pulse?.fire(); b.refresh()
        check("route drift closes without handoff",bu.closes==1 && bd.launched.isEmpty && !b.experimentBusy)
        let (c,cd,cu)=make([row]); start(c); ack(cu); ProvisionFixture37.target=nil; c.refresh()
        check("target evidence loss blocks handoff",cu.closes==1 && cd.launched.isEmpty)
        let (e,ed,eu)=make([row]); start(e); e.foreground(false); e.foreground(true); e.refresh()
        check("background cancels without retry",eu.opens==1 && eu.closes==1 && ed.launched.isEmpty && !e.experimentBusy)
        let (f,fd,fu)=make([row]); start(f); fu.closeFails=true; f.cancelExperiment()
        check("uncertain UDP closure quarantines",f.operationsBlocked && fu.closes==1)
        f.search(selection:nil); start(f); f.foreground(false); f.foreground(true)
        check("UDP quarantine prevents all retries",fd.launched.isEmpty && fu.opens==1 && f.operationsBlocked)
        print("TOTAL \(n)/\(n)")
    }
}
