import Foundation

// IPv4 clear-text SmartConfig V1, full SSID, zero-length AP identity.
// Empty identity is a compatibility candidate, not a proven receiver wildcard.
enum V1Error: Error { case fields, route }
struct V1Plan {
    let guide = [515,514,513,512]
    let lengths: [Int]
    let marker: UInt8
    let sender: UInt32
}
enum V1Wire {
    static func crc(_ bytes: [UInt8]) -> UInt8 {
        bytes.reduce(0) { seed, byte in
            var r = seed ^ byte
            for _ in 0..<8 { r = (r >> 1) ^ ((r & 1) != 0 ? 0x8c : 0) }
            return r
        }
    }
    static func bytes(_ ip: UInt32) -> [UInt8] {
        [24,16,8,0].map { UInt8(truncatingIfNeeded: ip >> $0) }
    }
    static func make(ssid: String, password: String, sender: UInt32) throws -> V1Plan {
        let s = Array(ssid.utf8), p = Array(password.utf8)
        guard (1...32).contains(s.count), (8...63).contains(p.count), !s.contains(0), !p.contains(0) else { throw V1Error.fields }
        guard sender != 0, sender != UInt32.max else { throw V1Error.route }
        let marker = UInt8(9+p.count+s.count)
        var raw = [marker,UInt8(p.count),crc(s),crc([]),0] + bytes(sender) + p + s
        raw[4] = raw.reduce(0,^)
        // Empty BSSID: no indexed MAC bytes, CRC of empty data only.
        let lengths = raw.enumerated().flatMap { i, b -> [Int] in
            let c = Int(crc([b,UInt8(i)])), v = Int(b)
            return [40+(c&240)+(v>>4),296+i,40+((c&15)<<4)+(v&15)]
        }
        return V1Plan(lengths:lengths,marker:marker,sender:sender)
    }
    static func multicast(_ group: Int) -> UInt32 {
        let n = UInt32(1+group%100)
        return (234<<24)|(n<<16)|(n<<8)|n
    }
    static func ack(_ data:[UInt8], source:UInt32, marker:UInt8) -> Bool {
        guard data.count==11, data[0]==marker, Array(data[7...10])==bytes(source) else { return false }
        let mac = data[1...6]
        return mac.first.map { $0 & 1 == 0 } == true && mac.contains { $0 != 0 }
    }
}

// Same multicast destination for each four-guide or three-datum group as SDK.
// Monotonic pacing, no catch-up bursts; finish a group at a phase boundary.
struct V1Schedule {
    struct Frame: Equatable { let length:Int; let destination:UInt32 }
    private var start:Int64?, due:Int64=0, last:Int64=0
    private var guideCursor=0, datumCursor=0, group=0, remaining=0, inGuide=true
    enum Step: Equatable { case wait, send(Frame), timeout, clockError }
    mutating func next(now:Int64, plan:V1Plan) -> Step {
        guard now>=0, now<=Int64.max-60001, now>=last else { return .clockError }
        last=now
        if start==nil { start=now; due=now }
        let elapsed=now-start!
        if elapsed>=60000 { return .timeout }
        guard elapsed<45000, now>=due else { return .wait }
        if remaining==0 {
            inGuide=elapsed%6000<2000
            remaining=inGuide ? 4 : 3
        }
        let length:Int
        if inGuide { length=plan.guide[guideCursor]; guideCursor=(guideCursor+1)%4 }
        else { length=plan.lengths[datumCursor]; datumCursor=(datumCursor+1)%plan.lengths.count }
        let frame=Frame(length:length,destination:V1Wire.multicast(group))
        remaining-=1
        if remaining==0 { group=(group+1)%100 }
        due=now+8
        return .send(frame)
    }
}
