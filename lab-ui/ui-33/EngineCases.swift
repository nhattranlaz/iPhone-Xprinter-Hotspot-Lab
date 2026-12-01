import Foundation

final class MockUDP33: HostUDP {
    var opens=0, closes=0, replies=0
    var lengths:[Int]=[], packets:[HostPacket]=[]
    var closeFails=false
    func open(route:HostRoute,port:UInt16) throws { opens += 1 }
    func broadcast(length:Int,fill:UInt8,port:UInt16) throws { lengths.append(length) }
    func receive() throws -> HostPacket? { packets.isEmpty ? nil : packets.removeFirst() }
    func reply(_ bytes:[UInt8],to packet:HostPacket) throws { replies += 1 }
    func close() throws { closes += 1; if closeFails { throw HostFailure.close } }
}
final class Pulse33: HostPulseToken {
    let step:@MainActor () -> Bool
    init(_ step:@escaping @MainActor () -> Bool) { self.step=step }
    func cancel() {}
}
@main struct EngineCases33 {
    @MainActor static func main() throws {
        var n=0
        func check(_ label:String,_ pass:Bool) { guard pass else { fatalError("FAIL \(label)") }; n += 1; print("PASS \(label)") }
        let route=HostRoute(index:7,address:0xac140a01,mask:0xffff0000)
        let row=HostInterfaceRow(route:route,name:"synthetic",up:true,broadcast:true,excluded:false)
        let mode=VerifiedProvisionMode33(version:.v2,identity:.omittedV2Candidate)
        let udp=MockUDP33(); var now:Int64=0; var inventory:HostInventory = .rows([row]); var pulse:Pulse33?
        let owner=HostRouteOwner(udp:udp,inventory:{ inventory },clock:{ now },schedule:{ step in let p=Pulse33(step); pulse=p; return p })
        owner.setForeground(true)
        func submit(_ target:HostRoute? = route,_ m:VerifiedProvisionMode33? = mode,release:Bool=true,busy:Bool=false,ssid:String="LabNet",password:String="testpass1234",withOwner:Bool=true) -> ProvisionResult33 {
            ProvisionEngine33.submit(ssid:ssid,password:password,active:true,busy:busy,releaseAuthorized:release,verifiedTarget:target,mode:m,owner:withOwner ? owner:nil)
        }
        check("locked release no socket",!submit(release:false).accepted && udp.opens==0)
        check("unknown route no socket",!submit(nil).accepted && udp.opens==0)
        check("unknown mode no socket",!submit(route,nil).accepted && udp.opens==0)
        check("no owner no socket",!submit(withOwner:false).accepted && udp.opens==0)
        check("busy no socket",!submit(busy:true).accepted && udp.opens==0)
        check("bad fields no socket",!submit(ssid:"").accepted && udp.opens==0)
        inventory = .rows([])
        check("target absent no socket",!submit().accepted && udp.opens==0)
        inventory = .rows([row])
        check("V1 omitted identity rejected",!submit(route,VerifiedProvisionMode33(version:.v1,identity:.omittedV2Candidate)).accepted && udp.opens==0)
        check("mock V2 start",submit().accepted && udp.opens==1 && owner.active)
        check("duplicate tap no second socket",!submit().accepted && udp.opens==1 && owner.active)
        let expected=try WireEncoder.make(.v2,ssid:"LabNet",password:"testpass1234",identity:.omittedV2Candidate,padding:{0})
        now=299; _=pulse?.step(); check("initial delay",udp.lengths.isEmpty)
        for _ in expected.lengths { now += 1000; _=pulse?.step() }
        check("exact full SSID/password packet plan",udp.lengths == expected.lengths)
        udp.packets=[HostPacket(bytes:[0,2,1,2,3,4,5],source:0xac140a02,port:7001)]
        now += 1000; _=pulse?.step()
        check("ACK stops session and closes",owner.update.status == .acknowledged && !owner.active && udp.closes==1 && udp.replies==2)
        check("ACK not printer confirmation",ProvisionResult33.host(owner.update).message.contains("chưa xác nhận máy in"))
        check("new explicit attempt",submit().accepted && udp.opens==2)
        owner.setForeground(false)
        check("background cancels",owner.update.status == .cancelled && !owner.active && udp.closes==2)
        owner.setForeground(true)
        check("foreground no auto restart",udp.opens==2 && !owner.active)
        check("third explicit attempt",submit().accepted && udp.opens==3)
        inventory = .rows([]); now += 1000; _=pulse?.step()
        check("route drift stops",owner.update.status == .failed(.route) && udp.closes==3 && !owner.active)
        inventory = .rows([row]); check("fourth explicit attempt",submit().accepted && udp.opens==4)
        udp.closeFails=true; _=owner.cancel()
        check("uncertain close blocks restart",owner.update.status == .failed(.close) && !submit().accepted && udp.opens==4)
        check("uncertain close remains visible",owner.update.status == .failed(.close) && submit().message.contains("Thoát hẳn"))
        print("TOTAL \(n)/22")
    }
}
