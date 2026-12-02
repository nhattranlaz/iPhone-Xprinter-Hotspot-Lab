import Foundation

// Test boundaries only: actual model, encoder, session, serial owner and driver;
// no OS network, Keychain, UIKit, or device credentials.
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
final class SyntheticHost47: HostUDP {
    private let lock=NSLock()
    private var rows:HostInventory
    private var tick:Int64=0
    private var packets:[HostPacket]=[]
    private var opened=0, sent=0, closed=0, replied=0
    private var failure:HostFailure?
    private var closeFails=false
    init(_ rows:HostInventory) { self.rows=rows }
    private func locked<T>(_ body:() throws->T) rethrows->T { lock.lock(); defer { lock.unlock() }; return try body() }
    func inventory()->HostInventory { locked { rows } }
    func clock()->Int64 { locked { tick } }
    func advance(_ value:Int64) { locked { tick=value } }
    func change(_ value:HostInventory) { locked { rows=value } }
    func inject(_ packet:HostPacket) { locked { packets.append(packet) } }
    func failSend(_ value:HostFailure) { locked { failure=value } }
    func failClose() { locked { closeFails=true } }
    func snapshot()->(opens:Int,sends:Int,closes:Int,replies:Int) { locked { (opened,sent,closed,replied) } }
    func open(route:HostRoute,port:UInt16)throws { locked { opened+=1 } }
    func broadcast(length:Int,fill:UInt8,port:UInt16)throws { try locked { if let failure { throw failure }; sent+=1 } }
    func receive()throws->HostPacket? { locked { packets.isEmpty ? nil : packets.removeFirst() } }
    func reply(_ bytes:[UInt8],to packet:HostPacket)throws { locked { precondition(bytes == [1]); replied+=1 } }
    func close()throws { try locked { closed+=1; if closeFails { throw HostFailure.close } } }
}
@MainActor enum DarwinHostInventory { static func read()->HostInventory { Fixture47.host.inventory() } }
@MainActor enum Fixture47 {
    static var root:URL!
    static var host:SyntheticHost47!
    static var owner:HostRouteOwner46?
    static var owners=0
    static func makeOwner(_ journal:ConnectionLog44)->HostRouteOwner46 {
        owners+=1
        let h=host!
        let o=HostRouteOwner46(udp:h,inventory:{h.inventory()},clock:{h.clock()})
        owner=o; return o
    }
}
@main struct ModelCases47 {
    @MainActor static func main() throws {
        var n=0
        func check(_ label:String,_ ok:Bool) { guard ok else { print("FAIL \(label)"); exit(1) }; n+=1; print("PASS \(label)") }
        func wait(_ condition:()->Bool)->Bool {
            let end=DispatchTime.now().uptimeNanoseconds+3_000_000_000
            while DispatchTime.now().uptimeNanoseconds<end { if condition(){return true}; Thread.sleep(forTimeInterval:0.002) }
            return condition()
        }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { Fixture47.owner?.cancel(); Fixture47.owner=nil; AppleDiscovery.fixture=nil; try? FileManager.default.removeItem(at:root) }
        let route=HostRoute(index:7,address:0xc0a80101,mask:0xfffffffc)
        let row=Record(index:7,ip:"192.168.1.1",mask:"255.255.255.252",kind:.local,bound:true)
        let iface=HostInterfaceRow(route:route,name:"synthetic",up:true,broadcast:true,excluded:false)
        let peer=HostPacket(bytes:[1,2,1,2,3,4,5],source:0xc0a80102,port:7002)
        let ssid="SYNTHETIC-LAB-47", password="MockPassword47!"
        var serial=0
        func make(_ saved:Bool=false)->(LabScreenModel,AppleDiscovery,ProfileStore,SyntheticHost47) {
            _=Fixture47.owner?.cancel(); Fixture47.owner=nil; serial+=1
            Fixture47.root=root.appendingPathComponent("fixture-\(serial)")
            let folder=Fixture47.root.appendingPathComponent("CleanDiscovery")
            try! FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            let store=ProfileStore(url:folder.appendingPathComponent("printer-profile.json"))
            if saved { try! store.save(Profile(host:peer.source,stableID:nil)) }
            AppleDiscovery.initialRecords=[row]; AppleDiscovery.clock=0
            let host=SyntheticHost47(.rows([iface])); Fixture47.host=host; Fixture47.owners=0
            WiFiKeychain44.value=nil; WiFiKeychain44.writes=0; WiFiKeychain44.reads=0
            WiFiKeychain44.writeStatus=0; WiFiKeychain44.readStatus=0
            let model=LabScreenModel(); model.foreground(true)
            return (model,AppleDiscovery.fixture!,store,host)
        }
        func start(_ m:LabScreenModel) { m.submitProvision(ssid:ssid,password:password) }
        func send(_ host:SyntheticHost47)->Bool { host.advance(300); AppleDiscovery.clock=300; return wait {host.snapshot().sends==1} }
        let (m,d,store,h)=make()
        check("initial model no transport",Fixture47.owners==0 && d.launched.isEmpty && m.ipDraft.isEmpty)
        m.reconnect(); check("missing IP instructs search",m.copiedLog().contains("Chưa có IP") && Fixture47.owners==0)
        m.ipDraft="bad"; m.reconnect(); check("invalid IP not sent",d.launched.isEmpty && m.copiedLog().contains("IP không hợp lệ"))
        m.ipDraft=format(peer.source); m.reconnect()
        check("manual reconnect uses only TCP",d.launched.count==1 && Fixture47.owners==0 && WiFiKeychain44.writes==0 && h.snapshot().opens==0)
        d.finish(d.launched.last!,.open); m.refresh()
        check("unique candidate fills IP",m.ipDraft==format(peer.source) && m.readyIP==nil)
        m.testPrint(peer.source); m.printer.sent(); m.printer.close()
        check("before paper no profile",store.load()==nil && m.sent)
        m.confirmPaper(); check("paper saves confirmed IP",store.load()?.host==peer.source && m.savedIP==format(peer.source))
        m.foreground(false); m.foreground(true); check("foreground prefill",m.ipDraft==format(peer.source))
        let (a,ad,_,_)=make(); a.searchNetwork()
        check("independent search does not construct UDP",ad.launched.count==1 && Fixture47.owners==0 && WiFiKeychain44.writes==0)
        ad.finish(ad.launched.last!,.open); a.refresh(); check("search fills candidate",a.ipDraft==format(peer.source) && a.readyIP==nil)
        let (p,pd,ps,ph)=make(); p.submitProvision(ssid:"",password:password)
        check("invalid fields no Keychain or UDP",WiFiKeychain44.writes==0 && Fixture47.owners==0)
        start(p); check("valid tap stores mock credentials and opens UDP",Fixture47.owners==1 && ph.snapshot().opens==1 && WiFiKeychain44.writes==1)
        check("mock Keychain values retained",WiFiKeychain44.value?.ssid==ssid && WiFiKeychain44.value?.password==password)
        p.searchNetwork(); check("provision blocks simultaneous search",pd.launched.isEmpty)
        check("real serial timer sends mock datagram",send(ph)); p.refresh()
        check("accepted count logged not RF",p.copiedLog().contains("RF chưa xác minh"))
        ph.inject(peer); check("worker receives ACK and closes",wait{Fixture47.owner?.update.status == .acknowledged} && ph.snapshot().replies==2 && ph.snapshot().closes==1)
        p.refresh(); check("ACK hands off to TCP",pd.launched.count==1 && p.copiedLog().contains("Đã nhận ACK"))
        p.refresh(); check("no duplicate handoff",pd.launched.count==1)
        pd.finish(pd.launched.last!,.open); p.refresh(); check("ACK and TCP not identity",p.readyIP==nil && ps.load()==nil)
        check("copied log excludes synthetic credentials",!p.copiedLog().contains(password) && !p.copiedLog().contains(ssid))
        let (b,bd,_,bh)=make(); WiFiKeychain44.writeStatus = -50; start(b)
        check("timeout fixture sends once",send(bh)); bh.advance(90300); AppleDiscovery.clock=90300
        check("worker reaches timeout",wait{Fixture47.owner?.update.status == .timeout}); b.refresh()
        check("mock keychain error and ACK timeout recorded",b.copiedLog().contains("Keychain lưu: mã -50") && b.copiedLog().contains("không nhận ACK") && bd.launched.count==1)
        let (r,rd,_,_)=make(true)
        check("saved profile prefilled without UDP",r.ipDraft==format(peer.source) && Fixture47.owners==0)
        r.resumeSavedIfEligible(); check("startup probes cached address only",rd.launched.count==1 && Fixture47.owners==0)
        rd.finish(rd.launched.last!,.timeout,route:false); r.refresh(); check("failed cached probe preserves saved profile",r.savedIP==format(peer.source) && r.readyIP==nil)
        WiFiKeychain44.value=WiFiKeychain44.Credentials(ssid:ssid,password:password)
        check("mock credential restore once",r.restoreCredentials()?.password==password && r.restoreCredentials()==nil && WiFiKeychain44.reads==1)
        check("restore does not start UDP or log credentials",Fixture47.owners==0 && !r.copiedLog().contains(password))
        let (f,fd,_,fh)=make(); start(f); fh.failSend(.os("sendto",EACCES)); fh.advance(300)
        check("worker reports permission-related error",wait{Fixture47.owner?.update.status == .failed(.os("sendto",EACCES))}); f.refresh()
        check("permission hint no discovery or auto resend",f.copiedLog().contains("Kiểm tra quyền Mạng cục bộ") && fd.launched.isEmpty && !f.experimentBusy && fh.snapshot().opens==1)
        let (g,gd,_,gh)=make(); start(g); g.foreground(false); g.foreground(true); gh.advance(300); Thread.sleep(forTimeInterval:0.03)
        check("background closes and does not replay",gh.snapshot().opens==1 && gh.snapshot().sends==0 && gh.snapshot().closes==1 && gd.launched.isEmpty)
        let (j,jd,_,jh)=make(); start(j); check("route drift fixture sent",send(jh)); jh.change(.rows([]))
        check("worker detects lost route",wait{Fixture47.owner?.update.status == .failed(.route)}); j.refresh()
        check("route drift blocks handoff",jd.launched.isEmpty && jh.snapshot().closes==1 && !j.experimentBusy)
        let (q,qd,_,qh)=make(); start(q); qh.failClose(); q.cancelExperiment(); q.searchNetwork(); start(q)
        check("uncertain UDP closure quarantines",q.operationsBlocked && qh.snapshot().opens==1 && qd.launched.isEmpty)
        let (k,kd,_,_)=make(true); k.reconnect(); kd.finish(kd.launched.last!,.denied,route:false); k.refresh()
        check("TCP denial logged and saved IP retained",k.machine.state == .permissionRequired && k.savedIP==format(peer.source) && k.copiedLog().contains("TCP bị từ chối"))
        print("TOTAL MODEL47 \(n)/37"); precondition(n==37)
    }
}
