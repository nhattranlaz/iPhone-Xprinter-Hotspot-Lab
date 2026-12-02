import Foundation

final class MockHost51: HostUDP {
    struct Sent { let length:Int; let destination:UInt32; let nanos:UInt64; let main:Bool }
    private let lock=NSLock()
    private var frames:[Sent]=[], ports:[UInt16]=[], closes=0
    private var packet:HostPacket?, inventory:HostInventory
    private var error:HostFailure?, closeFails=false
    init(_ inventory:HostInventory) { self.inventory=inventory }
    private func locked<T>(_ body:() throws->T) rethrows->T { lock.lock(); defer {lock.unlock()}; return try body() }
    func rows()->HostInventory { locked {inventory} }
    func change(_ value:HostInventory) { locked {inventory=value} }
    func inject(_ value:HostPacket) { locked {packet=value} }
    func fail(_ value:HostFailure) { locked {error=value} }
    func failClose() { locked {closeFails=true} }
    func snapshot()->([Sent],[UInt16],Int) { locked {(frames,ports,closes)} }
    func open(route:HostRoute,port:UInt16)throws { locked {ports.append(port)} }
    func transmit(length:Int,destination:UInt32)throws {try locked {if let error {throw error};frames.append(Sent(length:length,destination:destination,nanos:DispatchTime.now().uptimeNanoseconds,main:Thread.isMainThread))}}
    func receive()throws->HostPacket? {locked {let p=packet;packet=nil;return p}}
    func close()throws {try locked {closes+=1;if closeFails {throw HostFailure.close}}}
}
@main struct WorkerCases51 {
    @MainActor static func main() throws {
        var n=0
        func check(_ name:String,_ ok:Bool){guard ok else {print("FAIL \(name)");exit(1)};n+=1;print("PASS \(name)")}
        func wait(_ predicate:()->Bool)->Bool {let end=DispatchTime.now().uptimeNanoseconds+3_000_000_000;while DispatchTime.now().uptimeNanoseconds<end {if predicate(){return true};Thread.sleep(forTimeInterval:0.002)};return predicate()}
        let r=HostRoute(index:7,address:0xc0a80101,mask:0xfffffffc)
        let row=HostInterfaceRow(route:r,name:"synthetic",up:true,broadcast:true,excluded:false)
        let p=try V1Wire.make(ssid:"LabNet",password:"testpass",sender:r.address)
        let a=HostPacket(bytes:[p.marker,2,1,2,3,4,5,192,168,1,2],source:0xc0a80102,port:18266)
        func fixture()->(HostRouteOwner46,MockHost51){let u=MockHost51(.rows([row]));return(HostRouteOwner46(udp:u,inventory:{u.rows()}),u)}
        func submit(_ o:HostRouteOwner46,ssid:String="LabNet",route:HostRoute?=nil,active:Bool=true)->ProvisionResult33 {ProvisionEngine33.submit(ssid:ssid,password:"testpass",active:active,busy:false,releaseAuthorized:true,verifiedTarget:route ?? r,owner:o)}
        let (o,u)=fixture()
        check("inactive rejected",!submit(o,active:false).accepted && u.snapshot().1.isEmpty)
        o.setForeground(true)
        check("invalid credentials rejected",!submit(o,ssid:"").accepted && u.snapshot().1.isEmpty)
        check("start through actual engine",submit(o).accepted && u.snapshot().1==[18266])
        check("duplicate blocked",!submit(o).accepted && u.snapshot().1.count==1)
        check("real serial timer sends",wait{u.snapshot().0.count>=8})
        let frames=u.snapshot().0
        check("off UI thread",frames.allSatisfy{!$0.main})
        check("guide lengths exact",Array(frames.prefix(4).map(\.length))==p.guide)
        check("one address per guide group",frames.prefix(4).allSatisfy{$0.destination==0xea010101} && frames[4..<8].allSatisfy{$0.destination==0xea020202})
        check("no catch-up burst",zip(frames.dropFirst(),frames).allSatisfy{$0.nanos-$1.nanos>=5_000_000})
        u.inject(a)
        check("valid ACK closes",wait{o.update.status == .acknowledged} && u.snapshot().2==1 && !o.active)
        check("ACK source passed to model",o.update.response?.source==[192,168,1,2])
        let count=u.snapshot().0.count;Thread.sleep(forTimeInterval:0.03)
        check("no sends after ACK",u.snapshot().0.count==count)
        let (b,v)=fixture();b.setForeground(true);_ = submit(b);b.setForeground(false)
        check("background cancels",b.update.status == .cancelled && v.snapshot().2==1 && !b.active)
        b.setForeground(true);Thread.sleep(forTimeInterval:0.03)
        check("no automatic resend",v.snapshot().1.count==1)
        let (c,w)=fixture();c.setForeground(true);_ = submit(c);w.change(.rows([]))
        check("route loss closes",wait{c.update.status == .failed(.route)} && w.snapshot().2==1)
        let (d,x)=fixture();d.setForeground(true);x.fail(.os("sendto",EACCES));_ = submit(d)
        check("permission-related send failure",wait{d.update.status == .failed(.os("sendto",EACCES))} && x.snapshot().2==1 && !d.active)
        let (e,y)=fixture();e.setForeground(true);_ = submit(e);y.failClose();_ = e.cancel()
        check("close uncertainty preserved",e.update.status == .failed(.close) && !submit(e).accepted && y.snapshot().1.count==1)
        print("TOTAL WORKER51 \(n)/17")
        precondition(n==17)
    }
}
