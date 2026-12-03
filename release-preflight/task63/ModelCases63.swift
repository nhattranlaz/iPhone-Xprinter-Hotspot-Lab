import Foundation
@main struct ModelCases63 {
    @MainActor static func main() throws {
        var n=0
        func check(_ label:String,_ ok:Bool){guard ok else{print("FAIL \(label)");exit(1)};n+=1;print("PASS \(label)")}
        func wait(_ p:()->Bool)->Bool {let end=DispatchTime.now().uptimeNanoseconds+3_000_000_000;while DispatchTime.now().uptimeNanoseconds<end{if p(){return true};Thread.sleep(forTimeInterval:0.002)};return p()}
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer{Fixture51.owner?.cancel();Fixture51.owner=nil;AppleDiscovery.fixture=nil;try? FileManager.default.removeItem(at:root)}
        let r=HostRoute(index:7,address:0xc0a80101,mask:0xfffffffc)
        let row=Record(index:7,ip:"192.168.1.1",mask:"255.255.255.252",kind:.local,bound:true)
        let iface=HostInterfaceRow(route:r,name:"synthetic",up:true,broadcast:true,excluded:false)
        let ssid="SYNTHETIC-51",password="MockPass51!",ip:UInt32=0xc0a80102
        let marker=try V1Wire.make(ssid:ssid,password:password,sender:r.address).marker
        let ack=HostPacket(bytes:[marker,2,1,2,3,4,5,192,168,1,2],source:ip,port:18266)
        var serial=0
        func make(_ saved:Bool=false)->(LabScreenModel,AppleDiscovery,ProfileStore,ModelUDP51){
            Fixture51.owner?.cancel();Fixture51.owner=nil;serial+=1
            Fixture51.root=root.appendingPathComponent("fixture-\(serial)")
            let folder=Fixture51.root.appendingPathComponent("CleanDiscovery")
            try! FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            let store=ProfileStore(url:folder.appendingPathComponent("printer-profile.json"))
            if saved{try! store.save(Profile(host:ip,stableID:nil))}
            AppleDiscovery.clock=0;AppleDiscovery.initialRecords=[row]
            let host=ModelUDP51(.rows([iface]));Fixture51.host=host;Fixture51.owners=0
            WiFiKeychain44.value=nil;WiFiKeychain44.writes=0;WiFiKeychain44.reads=0;WiFiKeychain44.writeStatus=0
            let m=LabScreenModel();m.foreground(true);return(m,AppleDiscovery.fixture!,store,host)
        }
        func start(_ m:LabScreenModel){m.submitProvision(ssid:ssid,password:password)}
        let (m,d,store,h)=make()
        check("initial no transport",Fixture51.owners==0 && d.launched.isEmpty && m.ipDraft.isEmpty)
        m.reconnect();check("missing IP hint",m.copiedLog().contains("Chưa có IP"))
        m.chooseIP("bad");m.reconnect();check("invalid IP blocked",d.launched.isEmpty && m.copiedLog().contains("IP không hợp lệ"))
        m.chooseIP(format(ip));m.reconnect();check("manual TCP only",d.launched.count==1 && h.snapshot().opens==0 && WiFiKeychain44.writes==0)
        d.finish(d.launched.last!,.open);m.refresh();check("candidate prefill not identity",m.ipDraft==format(ip) && m.readyIP==nil)
        check("manual connection auto prints once",m.printer.jobs==[format(ip)] && m.trial != nil)
        m.refresh();m.testPrint(ip);check("refresh and duplicate tap do not duplicate print",m.printer.jobs.count==1)
        m.printer.sent();m.printer.close();check("paper required",m.sent && store.load()==nil)
        m.confirmPaper();check("profile really persisted",store.load()?.host==ip && m.savedIP==format(ip))
        m.foreground(false);m.foreground(true);check("foreground IP prefill",m.ipDraft==format(ip))
        let (s,sd,_,_)=make();s.searchNetwork();check("search independent",sd.launched.count==1 && Fixture51.owners==0 && WiFiKeychain44.writes==0)
        sd.finish(sd.launched.last!,.open);s.refresh();check("search fills IP",s.ipDraft==format(ip))
        check("unique scan requires owner authorization",s.printer.jobs.isEmpty && s.trial==nil)
        s.refresh();check("scan refresh never prints",s.printer.jobs.isEmpty)
        let (p,pd,ps,ph)=make();p.submitProvision(ssid:"",password:password);check("invalid fields no writes",WiFiKeychain44.writes==0 && Fixture51.owners==0)
        start(p);check("V1 tap saves mock keychain and opens",p.experimentBusy && WiFiKeychain44.writes==1 && ph.snapshot().opens==1)
        check("credential retained",WiFiKeychain44.value?.password==password && WiFiKeychain44.value?.ssid==ssid)
        p.searchNetwork();p.testPrint(ip);check("UDP excludes discovery and print",pd.launched.isEmpty && p.printer.jobs.isEmpty)
        check("worker sends",wait{ph.snapshot().sends==1});p.refresh()
        check("V1 and RF uncertainty logged",p.copiedLog().contains("ESP-Touch V1, Multicast") && p.copiedLog().contains("RF chưa xác minh"))
        ph.inject(ack);check("worker ACK closure",wait{Fixture51.owner?.update.status == .acknowledged} && ph.snapshot().closes==1)
        p.refresh();check("ACK one targeted TCP probe",pd.launched.count==1 && pd.launched[0].ip==ip && p.copiedLog().contains("Đã nhận ACK"))
        p.refresh();check("no duplicate handoff",pd.launched.count==1)
        pd.finish(pd.launched.last!,.open);p.refresh();check("ACK not proof of printer",p.readyIP==nil && ps.load()==nil)
        check("provision handoff does not arm reconnect print",p.printer.jobs.isEmpty)
        check("log excludes credentials",!p.copiedLog().contains(ssid) && !p.copiedLog().contains(password))
        let (t,td,_,th)=make();WiFiKeychain44.writeStatus = -50;start(t);check("timeout fixture sent",wait{th.snapshot().sends==1})
        th.advance(60000);AppleDiscovery.clock=60000;check("V1 timeout",wait{Fixture51.owner?.update.status == .timeout});t.refresh()
        check("timeout handoff and keychain error",td.launched.count==1 && t.copiedLog().contains("không nhận ACK") && t.copiedLog().contains("Keychain lưu: mã -50"))
        let (v,vd,_,vh)=make(true);check("saved IP startup",v.ipDraft==format(ip) && Fixture51.owners==0)
        v.resumeSavedIfEligible();check("saved probe only",vd.launched.count==1 && vh.snapshot().opens==0)
        vd.finish(vd.launched.last!,.denied,route:false);v.refresh();check("denial preserves IP",v.savedIP==format(ip) && v.machine.state == .permissionRequired)
        WiFiKeychain44.value=WiFiKeychain44.Credentials(ssid:ssid,password:password)
        check("restore once no UDP",v.restoreCredentials()?.password==password && v.restoreCredentials()==nil && vh.snapshot().opens==0)
        let (z,zd,_,_)=make(true);z.resumeSavedIfEligible();zd.finish(zd.launched.last!,.open);z.refresh()
        check("startup positive TCP does not print",z.printer.jobs.isEmpty && z.trial==nil)
        let (f,fd,_,fh)=make();fh.fail(.os("sendto",EACCES));start(f);check("worker denial",wait{Fixture51.owner?.update.status == .failed(.os("sendto",EACCES))});f.refresh()
        check("permission hint no handoff",f.copiedLog().contains("Kiểm tra quyền Mạng cục bộ") && fd.launched.isEmpty)
        let (g,gd,_,gh)=make();start(g);g.foreground(false);g.foreground(true);Thread.sleep(forTimeInterval:0.03)
        check("background no automatic replay",gh.snapshot().opens==1 && gh.snapshot().closes==1 && gd.launched.isEmpty)
        let (j,jd,_,jh)=make();start(j);jh.change(.rows([]));check("route loss",wait{Fixture51.owner?.update.status == .failed(.route)});j.refresh()
        check("route loss no discovery",jd.launched.isEmpty && !j.experimentBusy)
        let (q,qd,_,qh)=make();start(q);qh.failClose();q.cancelExperiment();q.searchNetwork();start(q)
        check("quarantine blocks all",q.operationsBlocked && qh.snapshot().opens==1 && qd.launched.isEmpty)
        print("TOTAL MODEL63 \(n)/40");precondition(n==40)
    }
}
