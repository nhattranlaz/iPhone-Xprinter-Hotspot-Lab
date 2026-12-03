import Foundation
final class MockDiagnostic65: DiagnosticUDP65 {
    var opens=0, finds=0, closes=0, reads=0
    var packets=[HostPacket](), openFails=false, findFails=false, readFails=false, closeFails=false
    func open(route:HostRoute)throws { opens+=1; if openFails { throw HostFailure.route } }
    func find()throws { finds+=1; if findFails { throw HostFailure.os("send",EIO) } }
    func receive()throws->HostPacket? { reads+=1; if readFails { throw HostFailure.os("receive",EIO) }; return packets.isEmpty ? nil : packets.removeFirst() }
    func close()throws { closes+=1; if closeFails { throw HostFailure.close } }
}
@main struct DiagnosticCases65 {
    @MainActor static func main() throws {
        var n=0
        func check(_ label:String,_ ok:Bool){precondition(ok,label);n+=1;print("PASS \(label)")}
        let r=HostRoute(index:30,address:0xac140a01,mask:0xfffffff0)
        let i=HostInterfaceRow(route:r,name:"synthetic",up:true,broadcast:true,excluded:false)
        let row=Record(index:30,ip:"172.20.10.1",mask:"255.255.255.240",kind:.local,bound:true)
        let scope=DiagnosticScope65.select(.rows([i]),[row])!
        let ip=parse("172.20.10.11")!, other=parse("172.20.10.4")!
        let mac:[UInt8]=[2,1,2,3,4,5], mac2:[UInt8]=[2,1,2,3,4,6]
        func packet(_ host:UInt32=ip,_ id:[UInt8]=mac,port:UInt16=9000)->HostPacket {
            var bytes=Array("XP0001FOUND".utf8)+id+[0,0]
            bytes += V1Wire.bytes(host)+[255,255,255,240]+[172,20,10,1]+[0,0,1]
            return HostPacket(bytes:bytes,source:host,port:port)
        }
        func owner()->RuntimeOwnership34 { var o=RuntimeOwnership34();o.setForeground(true);return o }
        check("dynamic scoped broadcast",scope.context.broadcast==0xac140a0f && scope.context.peers.count==13)
        check("no inventory no scope",DiagnosticScope65.select(.unavailable(1),[row])==nil)
        let wrong=Record(index:31,ip:row.ip,mask:row.mask,kind:.local,bound:true)
        check("interface mismatch rejected",DiagnosticScope65.select(.rows([i]),[wrong])==nil)
        let excluded=HostInterfaceRow(route:r,name:"excluded",up:true,broadcast:true,excluded:true)
        check("excluded interface rejected",DiagnosticScope65.select(.rows([excluded]),[row])==nil)
        var o=owner();let u=MockDiagnostic65(), s=DiagnosticSession65(u)
        check("no approval no socket",!s.start(approved:false,drained:true,scope:scope,now:0,owner:&o) && u.opens==0)
        check("no scope no socket",!s.start(approved:true,drained:true,scope:nil,now:0,owner:&o) && u.opens==0)
        check("undrained TCP blocks diagnostic",!s.start(approved:true,drained:false,scope:scope,now:0,owner:&o) && u.opens==0)
        o.setForeground(false);check("background blocks start",!s.start(approved:true,drained:true,scope:scope,now:0,owner:&o));o.setForeground(true)
        check("invalid clock blocks start",!s.start(approved:true,drained:true,scope:scope,now:Int.max,owner:&o))
        check("one explicit start one find",s.start(approved:true,drained:true,scope:scope,now:0,owner:&o) && u.opens==1 && u.finds==1)
        check("overlap rejected",!s.start(approved:true,drained:true,scope:scope,now:1,owner:&o) && u.finds==1)
        check("runtime blocks TCP and provisioning",!o.beginDiscovery(drained:true) && !o.beginPrint(drained:true) && o.beginProvision(drained:true)==nil)
        u.packets=[packet(),packet(),packet(other,mac2),packet(other,mac,port:9001),HostPacket(bytes:[1],source:ip,port:9000)]
        s.poll(scope:scope,now:10,owner:&o)
        check("no results before closure",s.replies.isEmpty && s.status == .waiting)
        s.poll(scope:scope,now:2999,owner:&o);check("no retry during wait",u.finds==1 && u.closes==0)
        s.poll(scope:scope,now:3000,owner:&o)
        check("bounded completion closes once",s.status == .complete && u.closes==1 && o.idle)
        check("duplicate collapse wrong port malformed ignored",s.replies.count==2 && s.replies.map(\.ip)==[other,ip])
        check("MAC comparison stays research only",ResearchReply64.match(enrolledMAC:mac,replies:s.replies)?.ip==ip)
        s.poll(scope:scope,now:4000,owner:&o);s.cancel(owner:&o);check("terminal no repeat or handoff",u.closes==1 && u.finds==1 && o.idle)
        check("explicit next start clears results",s.start(approved:true,drained:true,scope:scope,now:5000,owner:&o) && s.replies.isEmpty && u.finds==2)
        u.packets=[packet()];s.poll(scope:scope,now:5001,owner:&o);s.poll(scope:nil,now:5002,owner:&o)
        check("route drift discards candidates",s.status == .routeChanged && s.replies.isEmpty && o.idle)
        _=s.start(approved:true,drained:true,scope:scope,now:6000,owner:&o);o.setForeground(false);s.poll(scope:scope,now:6001,owner:&o)
        check("background closes and discards",s.status == .cancelled && s.replies.isEmpty && o.idle);o.setForeground(true)
        _=s.start(approved:true,drained:true,scope:scope,now:7000,owner:&o);s.poll(scope:scope,now:6999,owner:&o)
        check("clock rollback closes",s.status == .clockError && o.idle)
        _=s.start(approved:true,drained:true,scope:scope,now:8000,owner:&o);s.cancel(owner:&o)
        check("explicit cancel closes",s.status == .cancelled && o.idle)
        _=s.start(approved:true,drained:true,scope:scope,now:9000,owner:&o);s.poll(scope:scope,now:12000,owner:&o)
        check("no reply is empty observation not identity",s.status == .complete && s.replies.isEmpty && o.idle)
        _=s.start(approved:true,drained:true,scope:scope,now:13000,owner:&o);u.packets=Array(repeating:packet(),count:40)
        let reads=u.reads;s.poll(scope:scope,now:13001,owner:&o);check("per poll batch cap",u.reads-reads==8)
        for t in 2...4 { s.poll(scope:scope,now:13000+t,owner:&o) }
        check("packet cap fails closed",s.status == .limit && s.replies.isEmpty && o.idle)
        u.packets=[];u.openFails=true;check("open failure closes partial socket",!s.start(approved:true,drained:true,scope:scope,now:14000,owner:&o) && s.status == .transportError && o.idle);u.openFails=false
        u.findFails=true;check("send failure no retry",!s.start(approved:true,drained:true,scope:scope,now:15000,owner:&o) && s.status == .transportError && o.idle);u.findFails=false
        _=s.start(approved:true,drained:true,scope:scope,now:16000,owner:&o);u.readFails=true;s.poll(scope:scope,now:16001,owner:&o)
        check("receive failure closes",s.status == .transportError && o.idle);u.readFails=false
        _=s.start(approved:true,drained:true,scope:scope,now:17000,owner:&o);u.packets=[packet()];s.poll(scope:scope,now:17001,owner:&o);u.closeFails=true;s.poll(scope:scope,now:20000,owner:&o)
        check("uncertain close quarantines and hides observations",s.status == .quarantined && s.replies.isEmpty && o.phase == .quarantined)
        check("quarantine blocks all further operations",!s.start(approved:true,drained:true,scope:scope,now:21000,owner:&o) && !o.beginDiscovery(drained:true) && !o.beginPrint(drained:true))
        print("TOTAL DIAGNOSTIC65 \(n)/31");precondition(n==31)
    }
}
