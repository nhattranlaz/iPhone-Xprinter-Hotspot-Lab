import Foundation

// Adapted from esp-smartconfig-dart (Alija Bobija, MIT), commit
// ab982cec1e56b66340b6dacec27c2b036336d5d5; see reference-12/LICENSE-esp-smartconfig-dart.txt.
// V2 clear ASCII only. Zero BSSID is the reference's omission value, not a real AP MAC.
enum PasswordExperiment {
    static func prepare(password: String, host: TouchHost, portMark: Int = 0) throws -> PreparedAutoTouch {
        let p = Array(password.utf8)
        guard (8...63).contains(p.count), p.allSatisfy({ (32...126).contains($0) }) else { throw TouchError.credentials }
        guard host.destination != nil else { throw TouchError.context }
        guard (0...3).contains(portMark) else { throw TouchError.port }
        var head: [UInt8] = [0, UInt8(p.count), 0, TouchEncoder.crc(Array(repeating: 0, count: 6)), UInt8(1 | portMark << 3)]
        head.append(TouchEncoder.crc(head))
        var chunks = [head]
        for offset in stride(from: 0, to: p.count, by: 6) { chunks.append(Array(p[offset..<min(offset + 6, p.count)])) }
        let size = 1072 + chunks.count - 1
        var lengths = [1048, size, 1048, size]
        for (index, read) in chunks.enumerated() {
            // Match the selected Dart branch: CRC actual bytes read, not zero padding.
            let buf = read + Array(repeating: UInt8(0), count: 6 - read.count)
            let tailIsCRC = index != 0
            if tailIsCRC { lengths += Array(repeating: 128 + index - 1, count: 3) }
            for bit in 0..<(tailIsCRC ? 7 : 8) {
                var data = 0
                for j in 0..<6 { data |= Int((buf[5-j] >> bit) & 1) << j }
                lengths.append((bit << 7) | 64 | data)
            }
            if tailIsCRC { lengths.append((7 << 7) | 64 | Int(TouchEncoder.crc(read))) }
        }
        return PreparedAutoTouch(host: host, plan: TouchPlan(version: .v2, guide: [], data: lengths, marker: 0, listenPort: [18266, 28266, 38266, 48266][portMark]))
    }
}

// Compile-time source release lock, independent from the C native flags.
// Change only under a separately approved release. No user setting can change it.
enum ExperimentRelease {
    #if XPL_APPROVED_EXPERIMENT && os(iOS) && !targetEnvironment(simulator)
    static let enabled = true
    #else
    static let enabled = false
    #endif
    // A signed bundle marker selects the approved packaging path, NOT a runtime
    // entitlement verifier. The exported IPA must independently pass codesign/profile
    // checks before distribution. The OS enforces its actual entitlement and privacy.
    static func validPackage(bundle: String?, version: String?, build: String?, mode: String?, source: String?) -> Bool {
        guard bundle == "com.nhattranlaz.xprinterhotspotlab", version == "2.0", mode == "owner-lab-v2",
              let build, let number = Int(build), (1...9999).contains(number), String(number) == build,
              let source, source.utf8.count == 40,
              source.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }) else { return false }
        return true
    }
    static var packageSelected: Bool {
        guard enabled else { return false }
        let b = Bundle.main
        return validPackage(bundle: b.bundleIdentifier, version: b.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
                            build: b.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
                            mode: b.object(forInfoDictionaryKey: "XPLReleaseMode") as? String,
                            source: b.object(forInfoDictionaryKey: "XPLApprovedSource") as? String)
    }
}
struct ExperimentGate {
    var released: Bool
    var foreground: Bool
    var consent: Bool
    var hostConfirmed: Bool
    var signed: PreflightEvidence
    var permission: PreflightEvidence
    // Strict default preserved. The lab-only path never relabels UNKNOWN as VERIFIED.
    var osControlledFirstJoin = false
    var approvedPackagePath = false
    var allowed: Bool {
        let selectedLab = osControlledFirstJoin && approvedPackagePath
        return released && foreground && consent && hostConfirmed &&
            (signed == .verified || (selectedLab && signed == .unknown)) &&
            (permission == .verified || (selectedLab && permission == .unknown))
    }
}
// App owns this on the main actor; tests inject a memory channel. No credential persistence.
final class PasswordExperimentSession {
    private let driver: TouchDriver
    private let flow: AutoConnectFlow
    private(set) var active = false
    var blocksDiscovery: Bool { active || !driver.closed }
    init(channel: TouchChannel) {
        let d = TouchDriver(channel: channel)
        driver = d; flow = AutoConnectFlow(driver: d)
    }
    func start(password: String, host: TouchHost?, gate: ExperimentGate, discoveryIdle: Bool, now: Int) -> Bool {
        guard !blocksDiscovery, gate.allowed, discoveryIdle, let host else { return false }
        // Only try another documented V2 listening port on EADDRINUSE, before any send.
        // Rebuild the header with the corresponding port mark. No retry on other errors.
        for mark in 0...3 {
            guard let prepared = try? PasswordExperiment.prepare(password: password, host: host, portMark: mark) else { return false }
            if flow.start(prepared, current: host, allowed: gate.allowed, discoveryIdle: discoveryIdle, now: now) {
                active = true; return true
            }
            guard driver.closed, driver.lastError == EADDRINUSE else { return false }
        }
        return false
    }
    func tick(now: Int, host: TouchHost?, gate: ExperimentGate, discoveryIdle: Bool, handoff: (TouchHost) -> Bool) -> TouchRunResult {
        guard active else { return .stopped }
        let result = flow.tick(now: now, current: host, allowed: gate.allowed, discoveryIdle: discoveryIdle, handoff: { h in
            self.driver.closed && handoff(h)
        })
        switch result {
        case .waiting, .sent: break
        default: active = false
        }
        return result
    }
    @discardableResult func cancel() -> TouchRunResult {
        active = false
        return flow.cancel()
    }
}
