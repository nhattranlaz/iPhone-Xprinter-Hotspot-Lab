import Foundation

// Pure transport lifecycle. A send result is not a close result.
struct PrintLifecycle35 {
    enum Outcome: Equatable { case sent, probe, failed, abandoned }
    enum Action: Equatable { case none, send, cancel, closed(Outcome), uncertain }
    private(set) var token: UInt64 = 0
    private(set) var active = false
    private(set) var quarantined = false
    private var wantsPrint = false
    private var startedSend = false
    private var outcome: Outcome?
    mutating func begin(print: Bool) -> UInt64? {
        guard !active, !quarantined else { return nil }
        token &+= 1; active=true; wantsPrint=print; startedSend=false; outcome=nil
        return token
    }
    mutating func ready(_ id: UInt64) -> Action {
        guard active, token == id, outcome == nil, !startedSend else { return .none }
        if wantsPrint { startedSend=true; return .send }
        outcome = .probe; return .cancel
    }
    mutating func sent(_ id: UInt64, success: Bool) -> Action {
        guard active, token == id, startedSend, outcome == nil else { return .none }
        outcome = success ? .sent : .failed; return .cancel
    }
    mutating func stop(_ id: UInt64, abandoned: Bool = false) -> Action {
        guard active, token == id else { return .none }
        if outcome == .sent || outcome == .probe {
            // A failure or abandonment during close invalidates the provisional result.
            // The close request and its deadline already exist; do not repeat either.
            outcome = abandoned ? .abandoned : .failed
            return .none
        }
        guard outcome == nil else { return .none }
        outcome = abandoned ? .abandoned : .failed; return .cancel
    }
    mutating func closed(_ id: UInt64) -> Action {
        guard active, token == id else { return .none }
        active=false; let result=outcome ?? .failed; outcome=nil; return .closed(result)
    }
    mutating func closeDeadline(_ id: UInt64) -> Action {
        guard active, token == id, outcome != nil else { return .none }
        active=false; quarantined=true; outcome=nil; return .uncertain
    }
}

#if !os(iOS)
// Historical test fixture; excluded from the iOS application.
// XP-Q200 partial cutter: GS V 66 0 feeds to the cut position then cuts.
// Preserve the complete previously accepted receipt prefix and use one TCP send.
enum TestPrintPayload49 {
    static var bytes: Data {
        Data([0x1B,0x40]) + Data("XPRINTER IOS CLEAN LAB\nTCP 9100 PASS\n\n\n".utf8) + Data([0x1D,0x56,0x42,0x00])
    }
}

#endif

// Fixed synthetic short receipt. ASCII avoids an unverified printer code page.
enum SampleBillPayload73 {
    static let lines = [
        "PHIEU TINH TIEN",
        "BILL MAU - KHONG CO GIA TRI",
        "Ma: TEST-001",
        "Dai: MAU",
        "------------------------------",
        "Mon 1: 10.000 d",
        "Mon 2: 20.000 d",
        "------------------------------",
        "TONG TIEN: 30.000 d",
        "XIN KIEM TRA KY",
        "--- HET BILL MAU ---"
    ]
    static var bytes: Data {
        Data([0x1B,0x40]) + Data((lines.joined(separator: "\n") + "\n\n\n").utf8) + Data([0x1D,0x56,0x42,0x00])
    }
}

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

#if canImport(Network) && canImport(Combine)
import Network
import Combine

// Only selected by clean-discovery-project.yml. The legacy ios-clean target stays intact.
@MainActor final class PrinterTCPClient {
    enum Event { case closed(PrintLifecycle35.Outcome), uncertain }
    private var lifecycle=PrintLifecycle35()
    private var connection: NWConnection?
    private var deadline: Task<Void,Never>?
    private var completion: ((Event) -> Void)?
    private(set) var trace = PrintTrace70()
    private func note(_ stage: PrintTrace70.Stage, bytes: Int? = nil) {
        trace.add(stage, now: ProcessInfo.processInfo.systemUptime, bytes: bytes)
    }
    @discardableResult func printTest(ip: String, completion: @escaping (Event) -> Void) -> Bool {
        let bytes = SampleBillPayload73.bytes
        guard !ip.isEmpty, let id=lifecycle.begin(print:true) else { return false }
        self.completion=completion
        trace.begin(now: ProcessInfo.processInfo.systemUptime)
        note(.connectStart)
        let c=NWConnection(host:NWEndpoint.Host(ip),port:9100,using:.tcp)
        connection=c
        c.stateUpdateHandler={ [weak self] state in
            Task { @MainActor in
                guard let self, self.lifecycle.active, self.lifecycle.token == id else { return }
                switch state {
                case .ready:
                    self.note(.ready)
                    if self.lifecycle.ready(id) == .send {
                        self.note(.sendStarted, bytes: bytes.count)
                        self.connection?.send(content:bytes,completion:.contentProcessed { [weak self] error in
                            Task { @MainActor in
                                guard let self, self.lifecycle.active, self.lifecycle.token == id else { return }
                                self.note(error == nil ? .contentProcessed : .sendFailed, bytes: bytes.count)
                                self.apply(self.lifecycle.sent(id,success:error == nil),id:id)
                            }
                        })
                    }
                case .waiting: self.note(.waiting)
                case .failed: self.note(.transportFailed); self.apply(self.lifecycle.stop(id),id:id)
                case .cancelled: self.note(.cancelled); self.apply(self.lifecycle.closed(id),id:id)
                default: break
                }
            }
        }
        deadline=Task { @MainActor [weak self] in
            do { try await Task.sleep(nanoseconds:15_000_000_000) } catch { return }
            guard let self else { return }
            if self.lifecycle.active, self.lifecycle.token == id { self.note(.deadline) }
            self.apply(self.lifecycle.stop(id),id:id)
        }
        c.start(queue:.global(qos:.userInitiated)); return true
    }
    func cancel() {
        let id=lifecycle.token
        if lifecycle.active { note(.cancelRequested) }
        apply(lifecycle.stop(id,abandoned:true),id:id)
    }
    private func apply(_ action: PrintLifecycle35.Action,id: UInt64) {
        switch action {
        case .none,.send: return
        case .cancel:
            note(.closeRequested)
            deadline?.cancel()
            connection?.cancel()
            deadline=Task { @MainActor [weak self] in
                do { try await Task.sleep(nanoseconds:5_000_000_000) } catch { return }
                guard let self else { return }
                self.apply(self.lifecycle.closeDeadline(id),id:id)
            }
        case .closed(let result): finish(.closed(result))
        case .uncertain: note(.closeUncertain); finish(.uncertain)
        }
    }
    private func finish(_ event: Event) {
        deadline?.cancel(); deadline=nil
        connection?.stateUpdateHandler=nil; connection=nil
        let done=completion; completion=nil; done?(event)
    }
}
#endif
