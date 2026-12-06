import Foundation

enum Kind: String, Codable, Sendable { case local, excluded, unknown }
enum Failure: Error, Equatable, Sendable { case invalidMask, scopeTooLarge, unsupportedSubnet, noLocalContext, unsupportedScope, ambiguous, routeUnverified }
struct Record: Hashable, Sendable {
    let index: Int; let ip: String; let mask: String; let kind: Kind; let bound: Bool
}
func parse(_ s: String) -> UInt32? {
    let p = s.split(separator: ".", omittingEmptySubsequences: false)
    guard p.count == 4 else { return nil }
    var v: UInt32 = 0
    for a in p {
        guard !a.isEmpty, a.count <= 3, a.utf8.allSatisfy({ (48...57).contains($0) }), (a.count == 1 || a.first != "0"), let b = UInt8(a) else { return nil }
        v = (v << 8) | UInt32(b)
    }
    return v
}
func format(_ v: UInt32) -> String { [24,16,8,0].map { String((v >> $0) & 255) }.joined(separator: ".") }
func privateIP(_ v: UInt32) -> Bool { v >> 24 == 10 || v >> 20 == 0xac1 || v >> 16 == 0xc0a8 }
struct Context: Equatable, Sendable {
    let index: Int; let source: UInt32; let network: UInt32; let broadcast: UInt32; let peers: [UInt32]
    fileprivate init(index: Int, source: UInt32, network: UInt32, broadcast: UInt32, peers: [UInt32]) { self.index=index; self.source=source; self.network=network; self.broadcast=broadcast; self.peers=peers }
    func allows(_ ip: String) -> Bool { parse(ip).map { peers.contains($0) } ?? false }
}
func resolve(_ records: [Record], selection: Record? = nil) -> Result<Context, Failure> {
    let local = Array(Set(records.filter { $0.kind == .local }))
    if selection == nil && records.contains(where: { $0.kind == .unknown }) { return .failure(.routeUnverified) }
    guard !local.isEmpty else { return .failure(records.contains { $0.kind == .unknown } ? .routeUnverified : .noLocalContext) }
    let r: Record
    if let selected = selection { guard local.contains(selected) else { return .failure(.routeUnverified) }; r = selected }
    else { guard local.count == 1 else { return .failure(.ambiguous) }; r = local[0] }
    guard r.bound, r.index > 0 else { return .failure(.routeUnverified) }
    guard let a = parse(r.ip), privateIP(a) else { return .failure(.unsupportedScope) }
    guard let mask = parse(r.mask) else { return .failure(.invalidMask) }
    let inv = ~mask
    guard inv == UInt32.max || (inv & (inv &+ 1)) == 0 else { return .failure(.invalidMask) }
    let prefix = mask.nonzeroBitCount
    guard prefix >= 24 else { return .failure(.scopeTooLarge) }
    guard prefix <= 30 else { return .failure(.unsupportedSubnet) }
    let network = a & mask, broadcast = network | inv
    guard a > network, a < broadcast else { return .failure(.unsupportedSubnet) }
    let own = Set(records.compactMap { parse($0.ip) })
    let peers = ((network+1)..<broadcast).filter { !own.contains($0) }
    return .success(Context(index:r.index,source:a,network:network,broadcast:broadcast,peers:peers))
}
struct Profile: Codable, Equatable, Sendable {
    var schema = 1; let host: UInt32; let stableID: String?
    func encode() -> Data? { try? JSONEncoder().encode(self) }
    static func decode(_ data: Data) -> Profile? {
        guard data.count <= 4096, let p = try? JSONDecoder().decode(Profile.self,from:data), p.schema == 1, privateIP(p.host), p.stableID.map({ !$0.isEmpty && $0.utf8.count <= 128 }) ?? true else { return nil }; return p
    }
}
struct ProfileStore: Sendable {
    let url: URL
    func load() -> Profile? { guard let data = try? Data(contentsOf:url) else { return nil }; return Profile.decode(data) }
    func save(_ profile: Profile?) throws {
        if let profile { guard let data=profile.encode(), Profile.decode(data) == profile else { throw CocoaError(.fileWriteInapplicableStringEncoding) }; try data.write(to:url,options:.atomic) }
        else if FileManager.default.fileExists(atPath:url.path) { try FileManager.default.removeItem(at:url) }
    }
}
enum State: Equatable, Sendable { case idle, resolving, deferred, checkingPermission, searching, candidates, ready, permissionRequired, permissionUnknown, routeUnverified, noCandidate, incomplete, cancelled }
enum ProbeResult: Sendable { case open, refused, timeout, unreachable, denied, routeUnverified }
// Bounded TCP recovery; no Wi-Fi provisioning or printer payload.
enum ReconnectPolicy53 {
    static func window(permissionSweep: Bool, checking: Bool, total: Int, examined: Int, cached: Bool) -> Int {
        if permissionSweep {
            if total == 1 { return 15000 }
            if checking && examined == 0 { return 5000 }
            if total <= 13 { return 2000 }
        }
        return checking ? (permissionSweep ? 750 : 30000) : (cached && examined == 0 ? 1500 : 750)
    }
    static func classify(_ code: Int32) -> ProbeResult {
        switch code {
        case 0: return .open
        case ECONNREFUSED: return .refused
        case EACCES, EPERM: return .denied
        case EHOSTDOWN, EHOSTUNREACH, ENETDOWN, ENETUNREACH: return .unreachable
        default: return .timeout
        }
    }
    // Delay is bounded by the original request deadline, never extends it.
    // At most 6 attempts for a saved/manual target, 4 for initial search,
    // and 3 for the remaining short probes. Never retry denied/refused.
    static func retryDelay(result: ProbeResult, code: Int32, attempts: Int, window: Int, now: Int, deadline: Int) -> Int? {
        guard result == .unreachable || (result == .timeout && code == ETIMEDOUT), attempts > 0 else { return nil }
        let limit = window >= 10000 ? 6 : (window >= 4000 ? 4 : 3)
        let delay = window >= 10000 ? 2500 : (window >= 4000 ? 1000 : 500)
        guard attempts < limit, now < deadline, deadline-now > delay else { return nil }
        return delay
    }
}
struct Request: Equatable, Sendable {
    let epoch: UInt64; let ip: UInt32; let source: UInt32; let index: Int; let deadline: Int
    let port = 9100; let payload = Data()
}
struct Machine: Sendable {
    private(set) var profile: Profile?
    private(set) var state: State = .idle
    private(set) var epoch: UInt64 = 0
    private(set) var active: Set<UInt32> = []
    private(set) var requests: [Request] = []
    private(set) var cancellations: [Request] = []
    private(set) var candidates: [UInt32] = []
    private(set) var examined = 0, total = 0, terminalCount = 0
    private(set) var retryAfter = 0
    var printBusy = false
    private var ctx: Context?, queue: [UInt32] = [], deadlines: [UInt32:Int] = [:]
    private var cutoff = 0, lease: (host:UInt32, issued:Int, expiry:Int)?
    private var observed: [UInt32:Int] = [:]
    private var cachedFirst = false
    private var permissionSweep = false
    private var interactiveSmallScan = false
    private var draining: [Request] = []
    init(profile: Profile?) { self.profile = profile }
    mutating func start(_ c: Context, now: Int, authorized: Bool, permissionSweep: Bool = false, target: UInt32? = nil, interactive: Bool = false) {
        guard !printBusy else { if active.isEmpty { state = .deferred }; return }
        guard draining.isEmpty, now >= retryAfter else { return }
        if !active.isEmpty { if ctx != c { networkChanged(now:now) }; return }
        guard target.map({c.peers.contains($0)}) ?? true else { return }
        epoch &+= 1; ctx=c; lease=nil; candidates=[]; examined=0; requests=[]; cancellations=[]
        queue=target.map { [$0] } ?? c.peers; total=queue.count; observed=[:]; cachedFirst=false; self.permissionSweep=permissionSweep
        // Explicit small-LAN search uses the known direct-IP budget in parallel.
        // Preserve the existing 30s sweep cap and 16-socket ceiling.
        interactiveSmallScan=interactive && permissionSweep && target == nil && total <= 13
        if let saved=profile?.host, let i=queue.firstIndex(of:saved) { queue.remove(at:i); queue.insert(saved,at:0); cachedFirst=true }
        cutoff=now+(authorized ? 15000 : 30000); state=authorized ? .searching : .checkingPermission
        pump(now)
    }
    private mutating func pump(_ now: Int) {
        guard let c=ctx, state == .searching || state == .checkingPermission else { return }
        if now >= cutoff { end(state == .checkingPermission ? .permissionUnknown : .incomplete); return }
        let limit = interactiveSmallScan ? 16 : (state == .checkingPermission || cachedFirst ? 1 : 16)
        while active.count < limit, !queue.isEmpty {
            let ip=queue.removeFirst()
            let window=ReconnectPolicy53.window(permissionSweep:permissionSweep,checking:state == .checkingPermission,total:interactiveSmallScan ? 1 : total,examined:examined,cached:ip == profile?.host)
            let endTime=min(cutoff,now+window)
            active.insert(ip); deadlines[ip]=endTime
            requests.append(Request(epoch:epoch,ip:ip,source:c.source,index:c.index,deadline:endTime))
        }
        if active.isEmpty && queue.isEmpty { end(state == .checkingPermission ? .permissionUnknown : (candidates.isEmpty ? .noCandidate : .candidates)) }
    }
    mutating func complete(epoch e: UInt64, ip: UInt32, result: ProbeResult, route: Bool, now: Int) {
        guard e == epoch, active.contains(ip), let deadline=deadlines[ip] else { return }
        guard now < cutoff else { end(state == .checkingPermission ? .permissionUnknown : .incomplete); return }
        active.remove(ip); deadlines.removeValue(forKey:ip); examined += 1; cachedFirst=false
        if result == .denied { end(.permissionRequired); return }
        if result == .routeUnverified { end(.routeUnverified); return }
        if result == .open || result == .refused {
            guard route else { end(.routeUnverified); return }
        }
        let effective: ProbeResult = now >= deadline ? .timeout : result
        if state == .checkingPermission {
            if (effective == .timeout || effective == .unreachable) && permissionSweep && (!queue.isEmpty || (interactiveSmallScan && !active.isEmpty)) { pump(now); return }
            guard effective == .open || effective == .refused else { end(.permissionUnknown); return }
            state = .searching; if !interactiveSmallScan { cutoff=now+15000 }
        }
        if effective == .open { candidates.append(ip); candidates.sort(); observed[ip]=now }
        pump(now)
    }
    mutating func tick(_ now: Int) {
        if (state == .searching || state == .checkingPermission) && now >= cutoff { end(state == .checkingPermission ? .permissionUnknown : .incomplete) }
        // Transport must close each request by its deadline and report completion; tick enforces the global budget.
    }
    private mutating func end(_ next: State) {
        for request in requests where request.epoch == epoch && active.contains(request.ip) { cancellations.append(request); draining.append(request) }
        active=[]; queue=[]; deadlines=[:]; state=next; terminalCount += 1
        if next != .ready { lease=nil }
        if next != .candidates && next != .ready { candidates=[] }
    }
    mutating func closed(_ request: Request) { draining.removeAll { $0 == request } }
    mutating func cancel() { if state != .cancelled { end(.cancelled); epoch &+= 1 } }
    mutating func background() { cancel(); ctx=nil; retryAfter=0 }
    mutating func networkChanged(now: Int) { end(.resolving); epoch &+= 1; ctx=nil; retryAfter=now+500 }
    mutating func permissionRevoked() { end(.permissionRequired); epoch &+= 1; ctx=nil }
    mutating func verify(epoch e: UInt64, _ ip: UInt32, stableID: String, now: Int) -> Bool {
        guard e == epoch, fresh(ip,now:now), let expected=profile?.stableID else { return false }
        guard !stableID.isEmpty, stableID == expected else { if profile?.host == ip { profile=nil }; lease=nil; return false }
        profile=Profile(host:ip,stableID:expected); lease=(ip,now,now+30000); end(.ready); return true
    }
    mutating func confirm(epoch e: UInt64, _ ip: UInt32, paper: Bool, now: Int) -> Bool {
        guard e == epoch, paper, fresh(ip,now:now) else { return false }
        profile=Profile(host:ip,stableID:nil); lease=(ip,now,now+30000); end(.ready); return true
    }
    func eligibleCandidate(epoch e: UInt64, ip: UInt32, now: Int) -> Bool {
        e == epoch && state == .candidates && fresh(ip,now:now)
    }
    private func fresh(_ ip: UInt32, now: Int) -> Bool {
        guard state == .searching || state == .candidates, let t=observed[ip], candidates.contains(ip) else { return false }; return now >= t && now-t < 30000
    }
    func handoff(now: Int) -> UInt32? { guard state == .ready, !printBusy, let l=lease, now >= l.issued, now < l.expiry, draining.isEmpty else { return nil }; return l.host }
    #if !os(iOS)
    // Historical test helper; not part of the iOS target.
    static func bonjourEnabled(documentedService: String?) -> Bool { documentedService.map { !$0.isEmpty } ?? false }
    #endif
}
#if !os(iOS)
// Historical test-only coordinator. The app uses AdapterDriver on MainActor.
actor DiscoveryCoordinator {
    private var machine: Machine
    init(profile: Profile? = nil) { machine=Machine(profile:profile) }
    func snapshot() -> Machine { machine }
    func apply(_ update: @Sendable (inout Machine) -> Void) { update(&machine) }
}

#endif

// One explicit connection action may request one trial, never an identity claim.
struct AutoPrintIntent61 {
    private var epoch: UInt64?
    mutating func arm(_ value: UInt64) { epoch=value }
    mutating func cancel() { epoch=nil }
    mutating func consume(epoch current: UInt64, state: State, candidates: [UInt32], drained: Bool, foreground: Bool) -> UInt32? {
        guard let expected=epoch else { return nil }
        guard foreground, current==expected else { cancel(); return nil }
        if state == .checkingPermission || state == .searching { return nil }
        guard state == .candidates else { cancel(); return nil }
        guard drained else { return nil }
        cancel() // consume BEFORE invoking the print path, including failure.
        return candidates.count == 1 ? candidates.first : nil
    }
}
