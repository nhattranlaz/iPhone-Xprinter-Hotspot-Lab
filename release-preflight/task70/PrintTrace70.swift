// Bounded metadata only. Never stores receipt content, Wi-Fi credentials or endpoint.
struct PrintTrace70 {
    enum Stage: String {
        case connectStart, ready, waiting, sendStarted, contentProcessed, sendFailed
        case transportFailed, deadline, cancelRequested, closeRequested, cancelled, closeUncertain
    }
    private(set) var entries: [String] = []
    private var start: Double = 0
    mutating func begin(now: Double) { start = now; entries.removeAll(keepingCapacity: true) }
    mutating func add(_ stage: Stage, now: Double, bytes: Int? = nil) {
        if entries.count == 32 { entries.remove(at: 1) }
        let ms = Int(max(0, now - start) * 1000)
        entries.append("TCP +\(ms)ms \(stage.rawValue)" + (bytes.map { " bytes=\($0)" } ?? ""))
    }
}
