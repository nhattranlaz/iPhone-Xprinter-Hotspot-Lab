// Diagnostic-only evidence; never authorizes printing or profile enrollment.
struct FirstPrintSeries71 {
    enum Transport: String { case sent, failed, uncertain, notStarted }
    enum Paper: String { case complete, partial, none, unknown }
    struct Attempt {
        let number: Int
        let epoch: UInt64
        let elapsedMs: Int
        var result: Transport?
        var trace: [String] = []
    }
    private(set) var active: Attempt?
    private(set) var rows: [String] = []
    private var origin: Double?
    private var count = 0
    // A single trace source for both visible and copied logs, even before paper confirmation.
    var logRows: [String] {
        guard let a = active, let result = a.result else { return rows }
        return rows + [render(a, result: result, paper: "pending")]
    }
    private func render(_ a: Attempt, result: Transport, paper: String) -> String {
        "#\(a.number) epoch=\(a.epoch) +\(a.elapsedMs)ms tcp=\(result.rawValue) paper=\(paper)\n" + a.trace.joined(separator: "\n")
    }
    mutating func mark(now: Double) -> Bool {
        guard active == nil else { return false }
        origin = now; count = 0; rows = []; return true
    }
    mutating func begin(epoch: UInt64, now: Double) -> Int? {
        guard active == nil else { return nil }
        if origin == nil { origin = now }
        count += 1
        active = Attempt(number: count, epoch: epoch, elapsedMs: Int(max(0, now - (origin ?? now)) * 1000))
        return count
    }
    mutating func transport(_ result: Transport, trace: [String]) {
        guard var a = active, a.result == nil else { return }
        a.result = result; a.trace = Array(trace.prefix(32)); active = a
        if result != .sent { _ = paper(.unknown) }
    }
    @discardableResult mutating func paper(_ outcome: Paper) -> Bool {
        guard let a = active, let result = a.result, result == .sent || outcome == .unknown else { return false }
        if rows.count == 12 { rows.remove(at: 1) }
        rows.append(render(a, result: result, paper: outcome.rawValue))
        active = nil; return true
    }
}
