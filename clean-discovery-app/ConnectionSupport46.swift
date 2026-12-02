import Foundation

// Both UI and the transport queue may write. Do not pass credentials,
// packet contents, or arbitrary system error descriptions into this buffer.
final class ConnectionLog44 {
    enum Level: String { case info = "INFO", success = "OK", failure = "ERROR" }
    struct Entry: Identifiable, Equatable {
        let id: UInt64
        let time: Date
        let level: Level
        let message: String
    }
    private let lock=NSLock()
    private var buffer: [Entry] = []
    var entries: [Entry] { lock.lock(); defer { lock.unlock() }; return buffer }
    private var serial: UInt64 = 0
    let limit: Int
    init(limit: Int = 240) { self.limit = max(1, min(500, limit)) }
    func add(_ level: Level, _ message: String, time: Date = Date()) {
        lock.lock(); defer { lock.unlock() }
        serial &+= 1
        let clean = String(message.prefix(300)).replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\r", with: " ")
        buffer.append(Entry(id: serial, time: time, level: level, message: clean))
        if buffer.count > limit { buffer.removeFirst(buffer.count - limit) }
    }
    static func clock(_ date: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "HH:mm:ss"
        return f.string(from: date)
    }
    func copyText() -> String {
        entries.map { "\(Self.clock($0.time)) [\($0.level.rawValue)] \($0.message)" }.joined(separator: "\n")
    }
}

enum ConnectionPolicy44 {
    static func reconnectTarget(draft: String, saved: String?) -> String? {
        let input = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !input.isEmpty { return input }
        return saved
    }
    static func candidateDraft(_ candidates: [UInt32]) -> UInt32? {
        candidates.count == 1 ? candidates.first : nil
    }
    static func printTarget(draft: UInt32?, ready: UInt32?, candidates: [UInt32]) -> UInt32? {
        if let ready, draft == ready { return ready }
        if let draft, candidates.contains(draft) { return draft }
        return nil
    }
}
