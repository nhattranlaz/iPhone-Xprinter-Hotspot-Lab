import Foundation
@main struct ResearchCases64 {
    static func main() throws {
        var n=0
        func check(_ label:String,_ ok:Bool) { precondition(ok,label);n+=1;print("PASS \(label)") }
        let c=try resolve([Record(index:30,ip:"172.20.10.1",mask:"255.255.255.240",kind:.local,bound:true)]).get()
        let ip=parse("172.20.10.11")!, moved=parse("172.20.10.4")!
        let mac:[UInt8]=[2,1,2,3,4,5], other:[UInt8]=[2,1,2,3,4,6]
        func fixture(_ address:UInt32=ip,_ id:[UInt8]=mac,_ dhcp:UInt8?=1)->[UInt8] {
            var b=Array("XP0001FOUND".utf8)+id+[0,0]
            b += V1Wire.bytes(address)+[255,255,255,240]+[172,20,10,1]+[0,0]
            if let dhcp { b.append(dhcp) };return b
        }
        func decode(_ b:[UInt8],_ source:UInt32=ip)->ResearchReply64? { ResearchReply64.decode(b,source:source,context:c) }
        let good=decode(fixture())!, movedReply=decode(fixture(moved),moved)!, otherReply=decode(fixture(moved,other),moved)!
        check("reference layout IP MAC mask",good.ip==ip && good.mac==mac && good.mask==0xfffffff0)
        check("gateway DHCP field",good.gateway==c.source && good.dhcp==true)
        check("33 byte reply omits DHCP",decode(fixture(ip,mac,nil))?.dhcp==nil)
        check("DHCP off",decode(fixture(ip,mac,0))?.dhcp==false)
        check("truncated reply rejected",(0..<33).allSatisfy{decode(Array(fixture().prefix($0)))==nil})
        var wrong=fixture();wrong[0]=0;check("wrong response signature rejected",decode(wrong)==nil)
        check("oversized input rejected",decode(fixture()+Array(repeating:0,count:513))==nil)
        check("source must match reported IP",decode(fixture(),moved)==nil)
        check("external address rejected",decode(fixture(0x08080808),0x08080808)==nil)
        check("own address rejected",decode(fixture(c.source),c.source)==nil)
        check("broadcast address rejected",decode(fixture(c.broadcast),c.broadcast)==nil)
        check("zero address rejected",decode(fixture(0),0)==nil)
        check("zero MAC rejected",decode(fixture(ip,[0,0,0,0,0,0]))==nil)
        check("multicast MAC rejected",decode(fixture(ip,[3,1,2,3,4,5]))==nil)
        wrong=fixture();wrong[26]=0;check("different subnet mask rejected",decode(wrong)==nil)
        check("unknown DHCP flag rejected",decode(fixture(ip,mac,2))==nil)
        check("no enrolled MAC no match",ResearchReply64.match(enrolledMAC:nil,replies:[good])==nil)
        check("unique other device not match",ResearchReply64.match(enrolledMAC:mac,replies:[otherReply])==nil)
        check("same MAC different IP research match",ResearchReply64.match(enrolledMAC:mac,replies:[movedReply,good].filter{$0.ip==moved})==movedReply)
        check("duplicate identical replies collapse",ResearchReply64.match(enrolledMAC:mac,replies:[good,good])==good)
        check("same MAC two IPs ambiguous",ResearchReply64.match(enrolledMAC:mac,replies:[good,movedReply])==nil)
        check("same IP different MACs ambiguous",ResearchReply64.match(enrolledMAC:mac,replies:[good,decode(fixture(ip,other))!])==nil)
        check("other independent printer does not override",ResearchReply64.match(enrolledMAC:mac,replies:[good,otherReply])==good)
        // Existing ESP-Touch ACK validates six-byte identifier but returns only IP.
        let ack=[UInt8(23)]+mac+V1Wire.bytes(ip)
        check("V1 ACK identifier field accepted by existing code",V1Wire.ack(ack,source:ip,marker:23))
        check("V1 ACK different valid MAC also accepted",V1Wire.ack([23]+other+V1Wire.bytes(ip),source:ip,marker:23))
        print("TOTAL RESEARCH64 \(n)/25");precondition(n==25)
    }
}
