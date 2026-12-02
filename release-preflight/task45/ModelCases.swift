import Foundation
// Deliberately test-only boundaries. No Darwin socket, Security framework, or credentials from a device.
let errSecSuccess:Int32=0
let errSecItemNotFound:Int32 = -25300
enum WiFiKeychain44 {
    struct Credentials { let ssid:String; let password:String }
    static var value:Credentials?
    static var writes=0, reads=0
    static var writeStatus:Int32=0, readStatus:Int32=0
    static func save(ssid:String,password:String)->Int32 {
        writes+=1
        if writeStatus==0 { value=Credentials(ssid:ssid,password:password) }
        return writeStatus
    }
    static func load()->(Credentials?,Int32) {
        reads+=1
        if readStatus != 0 { return (nil,readStatus) }
        return (value,value == nil ? errSecItemNotFound : errSecSuccess)
    }
}
@MainActor enum DarwinHostInventory {
    static func read()->HostInventory { Fixture45.inventory }
}
@MainActor enum Fixture45 {
    static var root:URL!
    static var inventory:HostInventory = .rows([])
    static var clock:Int64=0
    static var pulse:TestPulse37?
    static var udp:MemoryUDP37?
    static var owners=0
    static func makeOwner(_ journal:ConnectionLog44)->HostRouteOwner {
        owners+=1
        let u=MemoryUDP37(); udp=u
        return HostRouteOwner(udp:u,inventory:{inventory},clock:{clock},schedule:{step in let p=TestPulse37(step); pulse=p; return p})
    }
}
@main struct ModelCases45 {
    @MainActor static func main() throws {
        var n=0
        func check(_ label:String,_ ok:Bool) { guard ok else { print("FAIL \(label)"); exit(1) }; n+=1; print("PASS \(label)") }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { AppleDiscovery.fixture=nil; Fixture45.pulse=nil; try? FileManager.default.removeItem(at:root) }
        let route=HostRoute(index:7,address:0xc0a80101,mask:0xfffffffc)
        let row=Record(index:7,ip:"192.168.1.1",mask:"255.255.255.252",kind:.local,bound:true)
        let iface=HostInterfaceRow(route:route,name:"synthetic",up:true,broadcast:true,excluded:false)
        let peer=HostPacket(bytes:[1,2,1,2,3,4,5],source:0xc0a80102,port:7002)
        let ssid="SYNTHETIC-LAB-45", password="MockPassword45!"
        var serial=0
        func make(_ saved:Bool=false)->(LabScreenModel,AppleDiscovery,ProfileStore) {
            serial+=1
            Fixture45.root=root.appendingPathComponent("fixture-\(serial)")
            let folder=Fixture45.root.appendingPathComponent("CleanDiscovery")
            try! FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            let store=ProfileStore(url:folder.appendingPathComponent("printer-profile.json"))
            if saved { try! store.save(Profile(host:peer.source,stableID:nil)) }
            AppleDiscovery.initialRecords=[row]; AppleDiscovery.clock=0
            Fixture45.inventory = .rows([iface]); Fixture45.clock=0; Fixture45.pulse=nil
            Fixture45.udp=nil; Fixture45.owners=0
            WiFiKeychain44.value=nil; WiFiKeychain44.writes=0; WiFiKeychain44.reads=0
            WiFiKeychain44.writeStatus=0; WiFiKeychain44.readStatus=0
            let model=LabScreenModel(); model.foreground(true)
            return (model,AppleDiscovery.fixture!,store)
        }
        func start(_ m:LabScreenModel) { m.submitProvision(ssid:ssid,password:password) }
        func send() { Fixture45.clock=300; AppleDiscovery.clock=300; _=Fixture45.pulse?.fire() }
        let (m,d,store)=make()
        check("initial model no transport",Fixture45.owners==0 && d.launched.isEmpty && m.ipDraft.isEmpty)
        m.reconnect()
        check("missing IP instructs search",m.copiedLog().contains("Chưa có IP") && Fixture45.owners==0)
        m.ipDraft="bad"; m.reconnect()
        check("invalid IP not sent",d.launched.isEmpty && m.copiedLog().contains("IP không hợp lệ"))
        m.ipDraft=format(peer.source); m.reconnect()
        check("manual reconnect uses only TCP",d.launched.count==1 && Fixture45.owners==0 && WiFiKeychain44.writes==0)
        d.finish(d.launched.last!,.open); m.refresh()
        check("unique candidate fills IP",m.ipDraft==format(peer.source) && m.readyIP==nil)
        m.testPrint(peer.source); m.printer.sent(); m.printer.close()
        check("before paper no profile",store.load()==nil && m.sent)
        m.confirmPaper()
        check("paper saves confirmed IP",store.load()?.host==peer.source && m.savedIP==format(peer.source))
        m.foreground(false); m.foreground(true)
        check("foreground prefill",m.ipDraft==format(peer.source))
        let (a,ad,_)=make()
        a.searchNetwork()
        check("independent search does not construct UDP",ad.launched.count==1 && Fixture45.owners==0 && WiFiKeychain44.writes==0)
        ad.finish(ad.launched.last!,.open); a.refresh()
        check("search fills candidate",a.ipDraft==format(peer.source) && a.readyIP==nil)
        let (p,pd,ps)=make()
        p.submitProvision(ssid:"",password:password)
        check("invalid fields no Keychain or UDP",WiFiKeychain44.writes==0 && Fixture45.owners==0)
        start(p)
        check("valid tap stores mock credentials and opens UDP",Fixture45.owners==1 && Fixture45.udp?.opens==1 && WiFiKeychain44.writes==1)
        check("mock Keychain values retained",WiFiKeychain44.value?.ssid==ssid && WiFiKeychain44.value?.password==password)
        p.searchNetwork()
        check("provision blocks simultaneous search",pd.launched.isEmpty)
        send(); p.refresh()
        check("accepted count logged not RF",Fixture45.udp?.sends==1 && p.copiedLog().contains("RF chưa xác minh"))
        Fixture45.udp?.packets=[peer]; Fixture45.clock=301; _=Fixture45.pulse?.fire(); p.refresh()
        check("ACK hands off to TCP",Fixture45.udp?.closes==1 && pd.launched.count==1 && p.copiedLog().contains("Đã nhận ACK"))
        pd.finish(pd.launched.last!,.open); p.refresh()
        check("ACK and TCP not identity",p.readyIP==nil && ps.load()==nil)
        check("copied log excludes synthetic credentials",!p.copiedLog().contains(password) && !p.copiedLog().contains(ssid))
        let (b,bd,_)=make()
        WiFiKeychain44.writeStatus = -50; start(b); send()
        Fixture45.clock=90300; AppleDiscovery.clock=90300; _=Fixture45.pulse?.fire(); b.refresh()
        check("mock keychain error and ACK timeout recorded",b.copiedLog().contains("Keychain lưu: mã -50") && b.copiedLog().contains("không nhận ACK") && bd.launched.count==1)
        let (r,rd,_)=make(true)
        check("saved profile prefilled without UDP",r.ipDraft==format(peer.source) && Fixture45.owners==0)
        r.resumeSavedIfEligible()
        check("startup probes cached address only",rd.launched.count==1 && Fixture45.owners==0)
        rd.finish(rd.launched.last!,.timeout,route:false); r.refresh()
        check("failed cached probe preserves saved profile",r.savedIP==format(peer.source) && r.readyIP==nil)
        WiFiKeychain44.value=WiFiKeychain44.Credentials(ssid:ssid,password:password)
        check("mock credential restore once",r.restoreCredentials()?.password==password && r.restoreCredentials()==nil && WiFiKeychain44.reads==1)
        check("restore does not start UDP or log credentials",Fixture45.owners==0 && !r.copiedLog().contains(password))
        print("TOTAL MODEL45 \(n)/24")
        precondition(n==24)
    }
}
