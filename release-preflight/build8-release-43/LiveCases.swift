import Foundation

@MainActor enum LiveFixture43 {
    static var owner: HostRouteOwner?
    static var inventory: HostInventory = .rows([])
}
@MainActor enum DarwinHostInventory {
    static func read() -> HostInventory { LiveFixture43.inventory }
}
@main struct LiveCases43 {
    @MainActor static func main() throws {
        var n=0
        func check(_ name:String,_ ok:Bool) {
            guard ok else { print("FAIL \(name)"); exit(1) }
            n+=1; print("PASS \(name)")
        }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { LiveFixture43.owner=nil; AppleDiscovery.fixture=nil; try? FileManager.default.removeItem(at:root) }
        let route=HostRoute(index:7,address:0xc0a80101,mask:0xfffffffc)
        let row=Record(index:7,ip:"192.168.1.1",mask:"255.255.255.252",kind:.local,bound:true)
        let iface=HostInterfaceRow(route:route,name:"synthetic",up:true,broadcast:true,excluded:false)
        let peer=HostPacket(bytes:[1,2,1,2,3,4,5],source:0xc0a80102,port:7002)
        var clock:Int64=0, pulse:TestPulse37?, serial=0
        func make(_ rows:[Record]=[]) -> (LabScreenModel,AppleDiscovery,MemoryUDP37,ProfileStore) {
            serial+=1
            let store=ProfileStore(url:root.appendingPathComponent("profile-\(serial).json"))
            AppleDiscovery.testStore=store; AppleDiscovery.initialRecords=rows
            AppleDiscovery.clock=0; clock=0; pulse=nil
            LiveFixture43.inventory = .rows([iface])
            let udp=MemoryUDP37()
            LiveFixture43.owner=HostRouteOwner(udp:udp,inventory:{ LiveFixture43.inventory },clock:{clock},schedule:{step in let p=TestPulse37(step); pulse=p; return p})
            let model=LabScreenModel(); model.foreground(true)
            return (model,AppleDiscovery.fixture!,udp,store)
        }
        func start(_ m:LabScreenModel) { m.submitProvision(ssid:"LabNet",password:"testpass") }
        func send() { clock=300; _=pulse?.fire() }
        func ack(_ udp:MemoryUDP37) { send(); udp.packets=[peer]; clock=301; _=pulse?.fire() }
        let (m,d,u,store)=make([row])
        check("initial idle no UDP or TCP",u.opens==0 && d.launched.isEmpty)
        m.submitProvision(ssid:"",password:"testpass")
        check("invalid fields blocked",u.opens==0 && !m.experimentBusy)
        LiveFixture43.inventory = .rows([])
        start(m); check("no current route blocked",u.opens==0)
        LiveFixture43.inventory = .rows([iface]); start(m)
        check("V2 starts without LAN scan",u.opens==1 && m.experimentBusy && d.launched.isEmpty)
        start(m); m.testPrint(peer.source)
        check("exclusive UDP owner",u.opens==1 && m.printer.jobs.isEmpty)
        ack(u); m.refresh()
        check("ACK closes UDP and probes peer",u.sends==1 && u.closes==1 && d.launched.count==1 && d.launched[0].ip==peer.source)
        m.refresh(); check("no duplicate handoff",d.launched.count==1)
        d.finish(d.launched[0],.open); m.refresh()
        check("TCP candidate not identity",m.machine.state == .candidates && m.readyIP==nil && store.load()==nil)
        m.testPrint(peer.source); m.printer.sent(); m.printer.close()
        check("explicit print still requires paper",m.sent && store.load()==nil)
        m.confirmPaper()
        check("paper confirms and stores IP",m.readyIP==format(peer.source) && store.load()?.host==peer.source)
        let (a,ad,au,_)=make([row]); start(a); send(); clock=90300; _=pulse?.fire(); a.refresh()
        check("sent timeout closes and discovers",au.sends==1 && au.closes==1 && ad.launched.count==1)
        let (b,bd,bu,_)=make([row]); start(b); LiveFixture43.inventory = .rows([]); clock=300; _=pulse?.fire(); b.refresh()
        check("route loss before send blocks discovery",bu.sends==0 && bu.closes==1 && bd.launched.isEmpty)
        let (c,cd,cu,_)=make([row]); start(c); c.foreground(false); c.foreground(true)
        check("background cancels without replay",cu.opens==1 && cu.closes==1 && cd.launched.isEmpty)
        let (f,fd,fu,_)=make([row]); start(f); fu.closeFails=true; f.cancelExperiment(); start(f)
        check("uncertain close quarantined",f.operationsBlocked && fu.opens==1 && fd.launched.isEmpty)
        let (r,rd,ru,rs)=make([row]); try rs.save(Profile(host:peer.source,stableID:nil))
        // Model already loaded the profile before save; build another model with saved store.
        AppleDiscovery.testStore=rs; let next=LabScreenModel(); next.foreground(true); next.resumeSavedIfEligible()
        let newDiscovery=AppleDiscovery.fixture!
        check("saved IP is one probe without reprovision",newDiscovery.launched.count==1 && newDiscovery.launched[0].ip==peer.source && ru.opens==0 && next.readyIP==nil && rd.launched.isEmpty && r.readyIP==nil)
        print("TOTAL LIVE \(n)/15")
    }
}
