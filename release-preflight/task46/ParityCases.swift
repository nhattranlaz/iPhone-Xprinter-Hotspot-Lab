import Foundation
final class TestUDP46: HostUDP {
    private let lock=NSLock()
    private var times:[UInt64]=[], lengths:[Int]=[], ports:[UInt16]=[], replies=0, closes=0
    private var pending:[HostPacket]=[]
    private var offMain=true
    private var failFirstPort:Bool
    init(failFirstPort:Bool=false) { self.failFirstPort=failFirstPort }
    func open(route:HostRoute,port:UInt16)throws {
        lock.lock(); defer { lock.unlock() }
        ports.append(port)
        if failFirstPort { failFirstPort=false; throw HostFailure.portInUse }
    }
    func broadcast(length:Int,fill:UInt8,port:UInt16)throws {
        lock.lock(); defer { lock.unlock() }
        precondition(port==7001 && fill==0)
        times.append(DispatchTime.now().uptimeNanoseconds); lengths.append(length)
        offMain = offMain && !Thread.isMainThread
    }
    func receive()throws->HostPacket? { lock.lock(); defer { lock.unlock() }; return pending.isEmpty ? nil : pending.removeFirst() }
    func reply(_ bytes:[UInt8],to packet:HostPacket)throws { lock.lock(); defer { lock.unlock() }; precondition(bytes==[1]); replies+=1 }
    func close()throws { lock.lock(); defer { lock.unlock() }; closes+=1 }
    func inject(_ p:HostPacket) { lock.lock(); defer { lock.unlock() }; pending.append(p) }
    func snapshot()->([UInt64],[Int],[UInt16],Int,Int,Bool) { lock.lock(); defer { lock.unlock() }; return (times,lengths,ports,replies,closes,offMain) }
}
@main struct ParityCases46 {
    static func main() throws {
        var n=0
        func check(_ label:String,_ ok:Bool) { guard ok else { print("FAIL \(label)"); exit(1) }; n+=1; print("PASS \(label)") }
        func wait(_ condition:()->Bool)->Bool { let deadline=Date().addingTimeInterval(3); while Date()<deadline { if condition(){return true}; Thread.sleep(forTimeInterval:0.005) }; return condition() }
        check("Hotspot /28 broadcast",SubnetBroadcast46.address(ip:0xac140a01,mask:0xfffffff0)==0xac140a0f)
        check("Wi-Fi /24 broadcast",SubnetBroadcast46.address(ip:0xc0a80121,mask:0xffffff00)==0xc0a801ff)
        check("/23 crosses octet",SubnetBroadcast46.address(ip:0xc0a80204,mask:0xfffffe00)==0xc0a803ff)
        check("/16 broadcast",SubnetBroadcast46.address(ip:0x0a010203,mask:0xffff0000)==0x0a01ffff)
        check("/31 and /32 invalid",SubnetBroadcast46.address(ip:0x0a000001,mask:0xfffffffe)==nil && SubnetBroadcast46.address(ip:0x0a000001,mask:0xffffffff)==nil)
        check("noncontiguous mask rejected",SubnetBroadcast46.address(ip:0x0a000001,mask:0xffff00ff)==nil)
        check("network and broadcast source rejected",SubnetBroadcast46.address(ip:0x0a000000,mask:0xffffff00)==nil && SubnetBroadcast46.address(ip:0x0a0000ff,mask:0xffffff00)==nil)
        check("zero mask rejected",SubnetBroadcast46.address(ip:0x0a000001,mask:0)==nil)
        check("permission hint not timeout",LocalAccess46.permissionRelated(EACCES) && LocalAccess46.permissionRelated(EPERM) && !LocalAccess46.permissionRelated(ETIMEDOUT))
        let executor=SerialExecutor46()
        check("reentrant exact serial context",executor.sync { executor.isCurrent && executor.sync { executor.isCurrent } })
        var timing=SendTiming46(); timing.accepted(at:100); timing.accepted(at:15_000_100); timing.accepted(at:115_000_100)
        check("measured accepted intervals",timing.count==3 && timing.minimum==15_000_000 && timing.maximum==100_000_000 && timing.summary.contains("RF chưa xác minh"))
        let log=ConnectionLog44(limit:240)
        DispatchQueue.concurrentPerform(iterations:600) { i in log.add(.info,"entry \(i)") }
        let entries=log.entries
        check("concurrent journal bounded and ordered",entries.count==240 && entries.map(\.id)==Array(361...600).map(UInt64.init))
        check("copy snapshot consistent",log.copyText().split(separator:"\n").count==240)
        let route=HostRoute(index:32,address:0xac140a01,mask:0xfffffff0)
        let row=HostInterfaceRow(route:route,name:"synthetic",up:true,broadcast:true,excluded:false)
        let u=TestUDP46(failFirstPort:true)
        let o=HostRouteOwner46(udp:u,inventory:{.rows([row])})
        let factory:(Int)throws->WirePlan = { try WireEncoder.make(.v2,ssid:"LabNet",password:"testpass",identity:.omittedV2Candidate,portMark:$0,padding:{0}) }
        check("inactive cannot open",o.start(version:.v2,verifiedTarget:route,makePlan:factory).status == .cancelled && u.snapshot().2.isEmpty)
        o.setForeground(true)
        check("route required before socket",o.start(version:.v2,verifiedTarget:nil,makePlan:factory).status == .failed(.route) && u.snapshot().2.isEmpty)
        check("V2 starts and falls back on occupied port",o.start(version:.v2,verifiedTarget:route,makePlan:factory).status == .waiting && u.snapshot().2==[18266,28266])
        check("single session excludes second start",o.start(version:.v2,verifiedTarget:route,makePlan:factory).status == .failed(.busy))
        check("real timer sends without main actor",wait {u.snapshot().0.count>=4} && u.snapshot().5)
        let s=u.snapshot()
        let plan=try factory(1)
        check("actual timer preserves encoder sequence",s.1==Array(plan.lengths.prefix(s.1.count)))
        check("no catch-up packet bursts",zip(s.0.dropFirst(),s.0).allSatisfy{$0-$1>=12_000_000})
        u.inject(HostPacket(bytes:[1,2,1,2,3,4,5],source:0xac140a02,port:7002))
        check("ACK replies twice then closes",wait{o.update.status == .acknowledged} && u.snapshot().3==2 && !o.active && u.snapshot().4==2)
        let count=u.snapshot().0.count; Thread.sleep(forTimeInterval:0.03)
        check("no packets after terminal close",u.snapshot().0.count==count)
        let v=TestUDP46(), c=HostRouteOwner46(udp:v,inventory:{.rows([row])}); c.setForeground(true)
        _=c.start(version:.v2,verifiedTarget:route,makePlan:factory); c.setForeground(false)
        check("background cancellation closes before sending",c.update.status == .cancelled && v.snapshot().0.isEmpty && v.snapshot().4==1)
        print("TOTAL PARITY46 \(n)/23"); precondition(n==23)
    }
}
