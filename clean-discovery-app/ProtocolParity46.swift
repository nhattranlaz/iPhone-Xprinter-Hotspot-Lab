import Foundation

// Directed broadcast on a valid local subnet; never guess a /24 or use a default address.
enum SubnetBroadcast46 {
    static func address(ip: UInt32, mask: UInt32) -> UInt32? {
        let inverse = ~mask
        guard mask != 0, inverse >= 3, inverse & (inverse &+ 1) == 0,
              ip != 0, ip != UInt32.max, ip != (ip & mask), ip != (ip | inverse) else { return nil }
        return (ip & mask) | inverse
    }
}

// A single serial queue owns the session and its timer. Reentrant calls are
// allowed only on this exact queue, including final cleanup from a timer callback.
final class SerialExecutor46 {
    private let key = DispatchSpecificKey<UInt8>()
    let queue = DispatchQueue(label: "xpl.esptouch.transport46", qos: .userInitiated)
    init() { queue.setSpecific(key:key,value:1) }
    func sync<T>(_ work: () throws -> T) rethrows -> T {
        if DispatchQueue.getSpecific(key:key) == 1 { return try work() }
        return try queue.sync(execute:work)
    }
    var isCurrent: Bool { DispatchQueue.getSpecific(key:key) == 1 }
}

// Track actual OS-accepted sends, without storing packet sizes or contents.
struct SendTiming46 {
    private(set) var count=0
    private(set) var minimum: UInt64?
    private(set) var maximum: UInt64?
    private var last: UInt64?
    mutating func accepted(at now:UInt64) {
        if let last, now >= last {
            let delta=now-last
            minimum=min(minimum ?? delta,delta)
            maximum=max(maximum ?? delta,delta)
        }
        last=now; count+=1
    }
    var summary:String {
        let minMS=minimum.map{String($0 / 1_000_000)} ?? "n/a"
        let maxMS=maximum.map{String($0 / 1_000_000)} ?? "n/a"
        return "UDP hệ thống chấp nhận \(count) gói; khoảng cách min/max \(minMS)/\(maxMS) ms; RF chưa xác minh"
    }
}

// A POSIX denial can have several causes; do not claim the user denied privacy.
enum LocalAccess46 {
    static func permissionRelated(_ code:Int32)->Bool { code == EACCES || code == EPERM }
}
