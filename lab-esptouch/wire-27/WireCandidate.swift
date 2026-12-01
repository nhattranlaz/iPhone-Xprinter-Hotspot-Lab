import Foundation

// Offline candidate only. No network APIs; not included in the iOS target.
// Clear IPv4 framing, independently expressed from pinned Espressif iOS source.
enum WireVersion { case v1, v2 }
enum WireIdentity { case known([UInt8]), omittedV2Candidate }
enum WireError: Error { case fields, identity, port, sender, padding }
struct WirePlan {
    let version: WireVersion
    let header: [UInt8]
    let guide: [Int]
    let lengths: [Int]
    let listenPort: Int
    let marker: UInt8
    var destinationPort: Int { 7001 }
    var fill: UInt8 { version == .v1 ? 49 : 0 }
}
enum WireEncoder {
    static func crc(_ bytes: [UInt8]) -> UInt8 {
        bytes.reduce(0) { value, byte in
            var r = value ^ byte
            for _ in 0..<8 { r = (r >> 1) ^ ((r & 1) == 1 ? 0x8c : 0) }
            return r
        }
    }
    static func validMAC(_ b: [UInt8]) -> Bool {
        b.count == 6 && b[0] & 1 == 0 && b.contains { $0 != 0 }
    }
    static func make(_ version: WireVersion, ssid: String, password: String,
                     identity: WireIdentity, senderIPv4: [UInt8]? = nil,
                     portMark: Int = 0, padding: () -> UInt8 = { UInt8.random(in: 0...127) }) throws -> WirePlan {
        let s = Array(ssid.utf8), p = Array(password.utf8)
        // Target protected Hotspot, not a generic open-network SDK. Byte counts, not Characters.
        guard (1...32).contains(s.count), (8...63).contains(p.count), !s.contains(0), !p.contains(0) else { throw WireError.fields }
        guard (0...3).contains(portMark), version == .v2 || portMark == 0 else { throw WireError.port }
        let mac: [UInt8]
        switch identity {
        case .known(let bytes):
            guard validMAC(bytes) else { throw WireError.identity }; mac = bytes
        case .omittedV2Candidate:
            guard version == .v2 else { throw WireError.identity }; mac = Array(repeating: 0, count: 6)
        }
        if version == .v1 {
            guard let ip = senderIPv4, ip.count == 4, ip != [0,0,0,0], ip != [255,255,255,255] else { throw WireError.sender }
            let count = 9 + p.count + s.count
            var raw = [UInt8(count), UInt8(p.count), crc(s), crc(mac), 0] + ip + p + s
            raw[4] = raw.reduce(0, ^)
            var indexed = raw.enumerated().map { ($0.offset, $0.element) }
            for (i,b) in mac.enumerated() { indexed.insert((count+i,b), at: min(5+4*i,indexed.count)) }
            let lengths = indexed.flatMap { (i,b) -> [Int] in
                let c = Int(crc([b,UInt8(i)])), v = Int(b)
                return [40+(c&240)+(v>>4), 296+i, 40+((c&15)<<4)+(v&15)]
            }
            return WirePlan(version: .v1, header: Array(raw.prefix(9)), guide: [515,514,513,512], lengths: lengths, listenPort: 18266, marker: UInt8(count))
        }
        func high(_ b: [UInt8]) -> Bool { b.contains { $0 > 127 } }
        func info(_ b: [UInt8]) -> UInt8 { UInt8(b.count) | (high(b) ? 128 : 0) }
        var header: [UInt8] = [info(s),info(p),0,crc(mac),UInt8(1 | portMark << 3)]
        header.append(crc(header))
        var blocks: [([UInt8],Bool)] = [(header,false)]
        // SDK pads password and SSID separately; no reserved data or AES in this candidate.
        for value in [p,s] {
            let encoded = high(value), width = encoded ? 5 : 6
            var bytes = value
            while bytes.count % width != 0 {
                let b = padding(); guard b < 128 else { throw WireError.padding }; bytes.append(b)
            }
            for i in stride(from: 0, to: bytes.count, by: width) {
                var block = Array(bytes[i..<(i+width)])
                if encoded { block.append(crc(block)) }
                blocks.append((block,!encoded))
            }
        }
        var lengths = [1048,1072+blocks.count-1,1048,1072+blocks.count-1]
        for (i,block) in blocks.enumerated() {
            let (b,tail) = block
            if i > 0 { lengths += Array(repeating: 127+i, count: 3) }
            for bit in 0..<(tail ? 7 : 8) {
                var value = 0
                for j in 0..<6 { value |= Int((b[5-j] >> bit) & 1) << j }
                lengths.append((bit << 7) | 64 | value)
            }
            if tail { lengths.append(960 | Int(crc(b))) }
        }
        return WirePlan(version: .v2, header: header, guide: [], lengths: lengths, listenPort: [18266,28266,38266,48266][portMark], marker: 0)
    }
}

// Nominal time policy, not a socket scheduler or an RF timing measurement.
enum WireTiming {
    static let v2InitialDelay = 300
    static let v2Timeout = 90_000 // measured from first send, as in SDK
    static func v2NextInterval(previous: Int, cycleFinished: Bool, elapsed: Int) -> Int {
        cycleFinished && elapsed > 45_000 ? 100 : previous
    }
    static func v2Gap(packetInterval: Int, cycleFinished: Bool, nextInterval: Int) -> Int {
        packetInterval + (cycleFinished ? nextInterval : 0)
    }
    static func v1Phase(_ elapsed: Int) -> String {
        if elapsed < 0 || elapsed >= 60_000 { return "done" }
        if elapsed >= 45_000 { return "receive" }
        return elapsed % 6_000 < 2_000 ? "guide" : "data"
    }
    static let v1Interval = 8
}
struct WireResponse: Equatable {
    let mac: [UInt8]
    let source: [UInt8]
    let replyCount: Int
    let isNew: Bool
    var replyPayload: [UInt8] { replyCount == 0 ? [] : [1] }
}
struct WireACK {
    private var seen = Set<[UInt8]>()
    // Caller must supply actual local-route/session evidence; response is not printer identity.
    mutating func parse(_ bytes: [UInt8], source: [UInt8], plan: WirePlan, active: Bool, sent: Bool, localPeer: Bool) -> WireResponse? {
        guard active, sent, localPeer, source.count == 4, bytes.count >= 7 else { return nil }
        let mac = Array(bytes[1...6]); guard WireEncoder.validMAC(mac) else { return nil }
        if plan.version == .v1 {
            guard bytes.count == 11, bytes[0] == plan.marker, Array(bytes[7...10]) == source else { return nil }
        }
        let isNew = seen.insert(mac).inserted
        // V2 replies twice even to a repeated response, but reports the result only once.
        if plan.version == .v1 && !isNew { return nil }
        return WireResponse(mac: mac, source: source, replyCount: plan.version == .v2 ? 2 : 0, isNew: isNew)
    }
}
