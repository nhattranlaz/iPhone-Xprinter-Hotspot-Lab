import Foundation
final class MockUDP: HostUDP {
    var opens=0, closes=0, sent:[Int]=[], destinations:[UInt32]=[], packets:[HostPacket]=[]
    var closeFails=false, sendFails=false, openFails=false
    func open(route:HostRoute,port:UInt16)throws { opens+=1; precondition(port==18266); if openFails { throw HostFailure.portInUse } }
    func transmit(length:Int,destination:UInt32)throws { if sendFails { throw HostFailure.os("sendto",13) }; sent.append(length); destinations.append(destination) }
    func receive()throws->HostPacket? { packets.isEmpty ? nil : packets.removeFirst() }
    func close()throws { closes+=1; if closeFails { throw HostFailure.close } }
}
@main struct SessionCases {
    static func main() throws {
        var n=0
        func check(_ label:String,_ ok:Bool) { precondition(ok,label); n+=1; print("PASS \(label)") }
        let r=HostRoute(index:32,address:0xac140a01,mask:0xfffffff0)
        let p=try V1Wire.make(ssid:"LabNet",password:"testpass",sender:r.address)
        let a=HostPacket(bytes:[p.marker,2,1,2,3,4,5,172,20,10,2],source:0xac140a02,port:18266)
        let u=MockUDP(),s=HostSession(udp:u)
        check("one fixed listener",s.start(route:r,now:0,plan:p).status == .waiting && u.opens==1)
        check("duplicate start blocked",s.start(route:r,now:0,plan:p).status == .failed(.busy) && u.opens==1)
        u.packets=[a]
        check("pre-send ACK ignored",s.poll(now:0,currentRoute:r).sentCount==1 && s.active)
        check("guide sent to first group",u.sent==[515] && u.destinations==[0xea010101])
        check("no early send",s.poll(now:7,currentRoute:r).sentCount==1)
        u.packets=[HostPacket(bytes:a.bytes,source:0xac140a03,port:18266)]
        check("wrong source ACK ignored",s.poll(now:8,currentRoute:r).sentCount==2)
        u.packets=[a]
        let ack=s.poll(now:9,currentRoute:r)
        check("valid ACK closes once",ack.status == .acknowledged && !s.active && u.closes==1 && ack.response?.source==[172,20,10,2])
        check("no post terminal send",s.poll(now:99,currentRoute:r).sentCount==2 && u.sent.count==2)
        check("fresh session permitted",s.start(route:r,now:100,plan:p).status == .waiting)
        _=s.poll(now:100,currentRoute:r)
        check("receive only after send window",s.poll(now:45100,currentRoute:r).sentCount==1)
        check("timeout closes",s.poll(now:60100,currentRoute:r).status == .timeout && !s.active)
        _=s.start(route:r,now:70000,plan:p)
        check("route drift closes",s.poll(now:70001,currentRoute:nil).status == .failed(.route))
        _=s.start(route:r,now:80000,plan:p); u.sendFails=true
        check("send error closes",s.poll(now:80000,currentRoute:r).status == .failed(.os("sendto",13)) && !s.active)
        u.sendFails=false;u.openFails=true
        let before=u.opens
        check("port collision no alternate",s.start(route:r,now:90000,plan:p).status == .failed(.portInUse) && u.opens==before+1)
        u.openFails=false; _=s.start(route:r,now:100000,plan:p)
        check("cancel closes",s.cancel().status == .cancelled && !s.active)
        _=s.start(route:r,now:110000,plan:p);u.closeFails=true
        check("uncertain close quarantines",s.cancel().status == .failed(.close) && !s.active)
        check("quarantine blocks restart",s.start(route:r,now:120000,plan:p).status == .failed(.busy))
        print("TOTAL SESSION50 \(n)/17")
    }
}
