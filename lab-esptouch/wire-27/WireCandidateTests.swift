import Foundation

@main struct WireCandidateTests {
    static func main() throws {
        var n = 0
        func check(_ label: String, _ ok: Bool) {
            guard ok else { print("FAIL \(label)"); exit(1) }
            n += 1; print("PASS \(label)")
        }
        func make(_ s: String = "LabSSID", _ p: String = "PPPPPPPP", _ mark: Int = 0, pad: UInt8 = 0) throws -> WirePlan {
            try WireEncoder.make(.v2, ssid: s, password: p, identity: .omittedV2Candidate, portMark: mark, padding: { pad })
        }
        func rejects(_ f: () throws -> WirePlan) -> Bool { (try? f()) == nil }
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
        for row in fixture.results {
            let plan = try make("LabSSID", String(repeating: "P", count: row.passwordBytes))
            check("V2 golden header \(row.passwordBytes)", plan.header == row.official.header)
            check("V2 golden full sequence \(row.passwordBytes)", plan.lengths == row.official.lengths)
        }
        check("CRC Dallas vector", WireEncoder.crc(Array("123456789".utf8)) == 0xa1)
        check("omission CRC", WireEncoder.crc(Array(repeating:0,count:6)) == 0)
        let plan = try make()
        check("destination port", plan.destinationPort == 7001)
        check("V2 zero payload fill", plan.fill == 0)
        check("header flags", plan.header == [7,8,0,0,1,19])
        for mark in 0...3 {
            let v = try make("LabSSID", "PPPPPPPP", mark)
            check("V2 port mark \(mark)", v.listenPort == [18266,28266,38266,48266][mark] && v.header[4] == UInt8(1 | mark << 3))
        }
        let utf = try make("Mạng", "testpass")
        check("UTF8 byte count and flag", utf.header[0] == 0x86 && utf.header[1] == 8)
        let mixed = try make("LabSSID", "pấssword")
        check("UTF8 password flag", mixed.header[1] == UInt8(0x80 | "pấssword".utf8.count))
        let extra = try JSONDecoder().decode([Extra].self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2])))
        for row in extra {
            let v = try make(row.ssid,row.password,row.portMark,pad:row.padding)
            check("extended header \(row.name)", v.header == row.header)
            check("extended sequence \(row.name)", v.lengths == row.lengths)
        }
        check("empty SSID rejected", rejects { try make("") })
        check("33-byte SSID rejected", rejects { try make(String(repeating:"S",count:33)) })
        check("UTF8 SSID overflow rejected", rejects { try make(String(repeating:"ế",count:11)) })
        check("short password rejected", rejects { try make("LabSSID","1234567") })
        check("64-byte password rejected", rejects { try make("LabSSID",String(repeating:"p",count:64)) })
        check("NUL rejected", rejects { try make("Lab\0SSID") })
        check("padding high bit rejected", rejects { try make(pad:128) })
        check("port overflow rejected", rejects { try make("LabSSID","testpass",4) })
        let mac: [UInt8] = [2,1,2,3,4,5], ip: [UInt8] = [172,20,10,1]
        check("known zero MAC rejected", rejects { try WireEncoder.make(.v2,ssid:"Lab",password:"testpass",identity:.known([0,0,0,0,0,0])) })
        check("V1 omission rejected", rejects { try WireEncoder.make(.v1,ssid:"Lab",password:"testpass",identity:.omittedV2Candidate,senderIPv4:ip) })
        check("V1 sender required", rejects { try WireEncoder.make(.v1,ssid:"Lab",password:"testpass",identity:.known(mac)) })
        let v1 = try WireEncoder.make(.v1,ssid:"Lab",password:"testpass",identity:.known(mac),senderIPv4:ip)
        check("V1 guide", v1.guide == [515,514,513,512])
        check("V1 ASCII one payload fill", v1.fill == 49)
        check("V1 full known vector", v1.lengths == [249,296,156,72,297,176,180,298,69,108,299,76,270,300,166,136,316,250,194,301,244,41,302,204,136,303,114,136,317,137,40,304,137,63,305,60,254,306,221,248,318,58,239,307,91,79,308,268,111,309,216,104,319,219,174,310,57,207,311,75,159,312,267,136,320,108,60,313,132,222,314,281,222,315,106,280,321,269])
        check("V1 marker and port", v1.marker == 20 && v1.listenPort == 18266)
        let v2Known = try WireEncoder.make(.v2,ssid:"Lab",password:"testpass",identity:.known(mac),portMark:2,padding:{0})
        check("V2 known full vector", v2Known.lengths == [1048,1075,1048,1075,99,224,324,464,579,705,836,960,128,128,128,89,200,372,448,622,767,895,987,129,129,129,112,240,320,448,624,752,880,994,130,130,130,80,200,352,480,576,728,888,963])
        check("V2 nominal initial and timeout", WireTiming.v2InitialDelay == 300 && WireTiming.v2Timeout == 90000)
        check("V2 no mid-cycle slow down", WireTiming.v2NextInterval(previous:15,cycleFinished:false,elapsed:46000) == 15)
        check("V2 cycle boundary slow down", WireTiming.v2NextInterval(previous:15,cycleFinished:true,elapsed:46000) == 100)
        check("V2 normal packet and cycle gaps", WireTiming.v2Gap(packetInterval:15,cycleFinished:false,nextInterval:15) == 15 && WireTiming.v2Gap(packetInterval:15,cycleFinished:true,nextInterval:100) == 115)
        check("V1 nominal phase boundaries", [0,1999,2000,5999,6000,44999,45000,59999,60000].map(WireTiming.v1Phase) == ["guide","guide","data","data","guide","data","receive","receive","done"] && WireTiming.v1Interval == 8)
        var ack = WireACK(); let peer: [UInt8] = [172,20,10,2], data = [UInt8(1)] + mac
        check("V2 rejects pre-send response", ack.parse(data,source:peer,plan:plan,active:true,sent:false,localPeer:true) == nil)
        check("V2 rejects off-route response", ack.parse(data,source:peer,plan:plan,active:true,sent:true,localPeer:false) == nil)
        check("V2 rejects inactive response", ack.parse(data,source:peer,plan:plan,active:false,sent:true,localPeer:true) == nil)
        check("V2 rejects invalid MAC", ack.parse([1,0,0,0,0,0,0],source:peer,plan:plan,active:true,sent:true,localPeer:true) == nil)
        check("V2 rejects truncated response", ack.parse([1,2],source:peer,plan:plan,active:true,sent:true,localPeer:true) == nil)
        check("V2 response two reply intents", ack.parse(data,source:peer,plan:plan,active:true,sent:true,localPeer:true) == WireResponse(mac:mac,source:peer,replyCount:2,isNew:true))
        check("V2 duplicate reply without duplicate result", ack.parse(data,source:peer,plan:plan,active:true,sent:true,localPeer:true) == WireResponse(mac:mac,source:peer,replyCount:2,isNew:false))
        var a1 = WireACK(); let response = [v1.marker] + mac + peer
        check("V1 rejects wrong marker", a1.parse([0]+mac+peer,source:peer,plan:v1,active:true,sent:true,localPeer:true) == nil)
        check("V1 rejects wrong IP", a1.parse(response,source:ip,plan:v1,active:true,sent:true,localPeer:true) == nil)
        check("V1 accepts known response", a1.parse(response,source:peer,plan:v1,active:true,sent:true,localPeer:true) == WireResponse(mac:mac,source:peer,replyCount:0,isNew:true))
        check("V1 duplicate result ignored", a1.parse(response,source:peer,plan:v1,active:true,sent:true,localPeer:true) == nil)
        check("ACK reply bytes", WireResponse(mac:mac,source:peer,replyCount:2,isNew:true).replyPayload == [1])
        print("TOTAL \(n)/\(n)")
    }
    struct Fixture: Decodable { let results: [Row] }
    struct Row: Decodable { let passwordBytes: Int; let official: Golden }
    struct Golden: Decodable { let header: [UInt8]; let lengths: [Int] }
    struct Extra: Decodable { let name: String; let ssid: String; let password: String; let portMark: Int; let padding: UInt8; let header: [UInt8]; let lengths: [Int] }
}
