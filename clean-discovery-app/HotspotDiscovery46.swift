import Foundation

// Connection-only probe lifecycle. All transitions are serialized by the caller.
// A cancellation callback is the sole proof of connection disposal.
struct TCPProbeLifecycle54 {
    enum Phase: Equatable { case idle, connecting, closing, backoff, finished, quarantined }
    enum Action: Equatable { case none, cancel, retry(Int), report(ProbeResult,Bool), quarantine }
    private(set) var phase: Phase = .idle
    private(set) var attempts=0
    private let started:Int, deadline:Int
    private var outcome:ProbeResult = .timeout
    private var verified=false, retryCode:Int32=0
    init(started:Int,deadline:Int) { self.started=started; self.deadline=deadline }
    mutating func begin(now:Int)->Bool {
        guard (phase == .idle || phase == .backoff), now<deadline else { return false }
        attempts+=1;phase = .connecting;return true
    }
    mutating func result(_ value:ProbeResult,verified:Bool,code:Int32=0)->Action {
        guard phase == .connecting else { return .none }
        outcome=value;self.verified=verified;retryCode=code;phase = .closing;return .cancel
    }
    mutating func stop(_ value:ProbeResult = .timeout)->Action {
        switch phase {
        case .idle,.backoff: phase = .finished;return .report(value,false)
        case .connecting: return result(value,verified:false)
        case .closing: outcome=value;verified=false;retryCode=0;return .none
        default: return .none
        }
    }
    mutating func closed(now:Int)->Action {
        if phase == .connecting { phase = .finished;return .report(.timeout,false) }
        guard phase == .closing else { return .none }
        if let delay=ReconnectPolicy53.retryDelay(result:outcome,code:retryCode,attempts:attempts,window:deadline-started,now:now,deadline:deadline) {
            phase = .backoff;return .retry(delay)
        }
        phase = .finished
        return now>=deadline ? .report(.timeout,false) : .report(outcome,verified)
    }
    mutating func closeExpired()->Action {
        guard phase == .closing else { return .none }
        phase = .quarantined;return .quarantine
    }
}

// A ready connection proves TCP reachability, not printer identity or interface binding.
// Missing optional metadata is not a contradiction. Explicit mismatches still fail closed.
enum TCPReadyEvidence56 {
    enum Endpoint: Equatable { case missing, invalid, ipv4(UInt32, UInt16) }
    static func accepts(pathSatisfied: Bool?, local: Endpoint, remote: Endpoint,
                        source: UInt32, target: UInt32, port: UInt16) -> Bool {
        guard pathSatisfied != false else { return false }
        switch local {
        case .missing: break
        case .invalid: return false
        case .ipv4(let ip, _): guard ip == source else { return false }
        }
        switch remote {
        case .missing: return true
        case .invalid: return false
        case .ipv4(let ip, let actualPort): return ip == target && actualPort == port
        }
    }
}

#if os(iOS)
import Network
import Darwin

// WWT2 V4 uses NWConnection(host:port:using:.tcp). Reuse that connection
// strategy, not its print operation. No probe ever sends printer data.
@MainActor final class AppleDiscovery {
    private let store:ProfileStore
    private let journal:ConnectionLog44
    private var ticker:Task<Void,Never>?
    private final class Slot {
        let request:Request
        var lifecycle:TCPProbeLifecycle54
        var connection:NWConnection?
        var stopped=false
        var pinnedRoute:HostRoute?
        var deadlineTask:Task<Void,Never>?, closeTask:Task<Void,Never>?, retryTask:Task<Void,Never>?
        init(_ request:Request,now:Int) { self.request=request;lifecycle=TCPProbeLifecycle54(started:now,deadline:request.deadline) }
    }
    private var slots:[Slot]=[]
    private(set) var closureUncertain=false
    init(store:ProfileStore,journal:ConnectionLog44) { self.store=store;self.journal=journal }
    static func now()->Int { Int(ProcessInfo.processInfo.systemUptime*1000) }
    private(set) lazy var driver=AdapterDriver(store:store,snapshot:{[weak self] in self?.records() ?? []},clock:{Self.now()},launch:{[weak self] in self?.start($0)},stop:{[weak self] in self?.stop($0)})
    func foreground(_ value:Bool) {
        driver.foreground(value)
        if !value { ticker?.cancel();ticker=nil;return }
        guard ticker==nil else { return }
        ticker=Task { @MainActor [weak self] in
            while !Task.isCancelled {
                do {try await Task.sleep(nanoseconds:250_000_000)} catch {return}
                guard let self,!Task.isCancelled else {return}
                self.driver.tick()
            }
        }
    }
    func records()->[Record] {
        let inventory=DarwinHostInventory.read()
        guard case .rows(let rows)=inventory else {return []}
        let selected=AutoHotspotRoute42.select(inventory)
        return Array(Set(rows.map {row in
            let usable=selected.map{$0==row.route && row.eligible} ?? false
            let unresolved=selected==nil && row.eligible && privateIP(row.route.address)
            return Record(index:Int(row.route.index),ip:format(row.route.address),mask:format(row.route.mask),kind:usable ? .local : (unresolved ? .unknown : .excluded),bound:usable)
        }))
    }
    private func current(_ q:Request)->HostRoute? {
        guard let route=AutoHotspotRoute42.select(DarwinHostInventory.read()),Int(route.index)==q.index,route.address==q.source,route.peer(q.ip),q.port==9100,q.payload.isEmpty else {return nil}
        return route
    }
    private func start(_ q:Request) {
        let slot=Slot(q,now:Self.now());slots.append(slot)
        // Launch asynchronously: AdapterDriver must finish its flush first.
        Task { @MainActor [weak self,weak slot] in
            guard let self,let slot else {return}
            self.attempt(slot)
        }
    }
    private func contains(_ slot:Slot)->Bool { slots.contains{$0===slot} }
    private func attempt(_ slot:Slot) {
        guard contains(slot) else {return}
        guard !slot.stopped else {apply(slot.lifecycle.stop(),slot);return}
        guard !closureUncertain,let route=current(slot.request),slot.pinnedRoute==nil || slot.pinnedRoute==route else {apply(slot.lifecycle.stop(.routeUnverified),slot);return}
        guard slot.connection==nil,slot.lifecycle.begin(now:Self.now()) else {apply(slot.lifecycle.stop(),slot);return}
        slot.pinnedRoute=route
        let q=slot.request,attempt=slot.lifecycle.attempts
        guard let port=NWEndpoint.Port(rawValue:UInt16(q.port)) else {apply(slot.lifecycle.stop(.routeUnverified),slot);return}
        let c=NWConnection(host:NWEndpoint.Host(format(q.ip)),port:port,using:.tcp)
        slot.connection=c
        c.stateUpdateHandler={ [weak self,weak slot] state in
            Task { @MainActor in
                guard let self,let slot,self.contains(slot),slot.lifecycle.attempts==attempt else {return}
                self.event(state,slot:slot)
            }
        }
        if slot.deadlineTask==nil {
            let delay=max(0,q.deadline-Self.now())
            slot.deadlineTask=Task { @MainActor [weak self,weak slot] in
                do {try await Task.sleep(nanoseconds:UInt64(delay)*1_000_000)} catch {return}
                guard let self,let slot,self.contains(slot) else {return}
                self.apply(slot.lifecycle.stop(),slot)
            }
        }
        journal.add(.info,"TCP \(format(q.ip)): NWConnection lần \(attempt)")
        c.start(queue:.main)
    }
    private func ipv4Endpoint(_ endpoint:NWEndpoint?)->(UInt32,UInt16)? {
        guard case let .hostPort(host,port)?=endpoint,case let .ipv4(address)=host,address.rawValue.count==4 else {return nil}
        return (address.rawValue.reduce(UInt32(0)){($0<<8)|UInt32($1)},port.rawValue)
    }
    // Interpret only actual IPv4 or canonical numeric host metadata.
    private func readyEndpoint(_ endpoint:NWEndpoint?)->TCPReadyEvidence56.Endpoint {
        guard let endpoint else {return .missing}
        if let value=ipv4Endpoint(endpoint) {return .ipv4(value.0,value.1)}
        if case let .hostPort(host,port)=endpoint,case let .name(name,_)=host,
           let ip=parse(name) {return .ipv4(ip,port.rawValue)}
        return .invalid
    }
    private func readyReachable(_ slot:Slot)->Bool {
        guard let connection=slot.connection else {return false}
        let path=connection.currentPath
        let local=readyEndpoint(path?.localEndpoint), remote=readyEndpoint(path?.remoteEndpoint)
        let ok=TCPReadyEvidence56.accepts(pathSatisfied:path.map{$0.status == .satisfied},
            local:local,remote:remote,source:slot.request.source,target:slot.request.ip,
            port:UInt16(slot.request.port))
        if ok && (local == .missing || remote == .missing) {
            journal.add(.info,"TCP ready; thiếu metadata endpoint, chỉ ghi nhận ứng viên trong phạm vi đã xác minh")
        }
        return ok
    }
    private func endpointsMatch(_ slot:Slot)->Bool {
        guard let path=slot.connection?.currentPath,path.status == .satisfied,
              let local=ipv4Endpoint(path.localEndpoint),let remote=ipv4Endpoint(path.remoteEndpoint) else {return false}
        return local.0==slot.request.source && remote.0==slot.request.ip && remote.1==UInt16(slot.request.port)
    }
    private func event(_ state:NWConnection.State,slot:Slot) {
        if case .cancelled=state {
            if slot.stopped { _=slot.lifecycle.stop() }
            slot.closeTask?.cancel();slot.closeTask=nil
            slot.connection?.stateUpdateHandler=nil;slot.connection=nil
            apply(slot.lifecycle.closed(now:Self.now()),slot);return
        }
        guard slot.lifecycle.phase == .connecting else {return}
        if slot.stopped {apply(slot.lifecycle.stop(),slot);return}
        guard !closureUncertain,current(slot.request)==slot.pinnedRoute else {apply(slot.lifecycle.stop(.routeUnverified),slot);return}
        switch state {
        case .ready:
            // Same .ready reachability signal as the accepted print transport.
            // current(request) was checked above and is checked again after close.
            let match=readyReachable(slot)
            if !match {journal.add(.failure,"TCP ready nhưng metadata đường truyền mâu thuẫn")}
            apply(slot.lifecycle.result(match ? .open : .routeUnverified,verified:match),slot)
        case .waiting(let error):
            // Network.framework may recover waiting routes within the same deadline.
            if case .posix(let code)=error {
                let result=ReconnectPolicy53.classify(code.rawValue)
                journal.add(.info,"TCP \(format(slot.request.ip)): waiting errno=\(code.rawValue)")
                if result == .denied {apply(slot.lifecycle.result(.denied,verified:false),slot)}
            }
            if slot.connection?.currentPath?.unsatisfiedReason == .localNetworkDenied {apply(slot.lifecycle.result(.denied,verified:false),slot)}
        case .failed(let error):
            var code:Int32=0
            if case .posix(let value)=error {code=value.rawValue}
            var result=code==0 ? ProbeResult.timeout : ReconnectPolicy53.classify(code)
            if slot.connection?.currentPath?.unsatisfiedReason == .localNetworkDenied {result = .denied}
            let verified=result == .refused && endpointsMatch(slot)
            if result == .refused && !verified {result = .timeout}
            journal.add(.failure,"TCP \(format(slot.request.ip)): errno=\(code), \(result)")
            apply(slot.lifecycle.result(result,verified:verified,code:code),slot)
        default:break
        }
    }
    private func apply(_ action:TCPProbeLifecycle54.Action,_ slot:Slot) {
        switch action {
        case .none:return
        case .cancel:
            guard let c=slot.connection else {quarantine(slot);return}
            c.cancel()
            slot.closeTask=Task { @MainActor [weak self,weak slot] in
                do {try await Task.sleep(nanoseconds:5_000_000_000)} catch {return}
                guard let self,let slot,self.contains(slot) else {return}
                self.apply(slot.lifecycle.closeExpired(),slot)
            }
        case .retry(let delay):
            slot.retryTask=Task { @MainActor [weak self,weak slot] in
                do {try await Task.sleep(nanoseconds:UInt64(delay)*1_000_000)} catch {return}
                guard let self,let slot,self.contains(slot) else {return}
                slot.retryTask=nil;self.attempt(slot)
            }
        case .report(let result,let verified):
            guard contains(slot),slot.connection==nil else {quarantine(slot);return}
            slot.deadlineTask?.cancel();slot.closeTask?.cancel();slot.retryTask?.cancel()
            slots.removeAll{$0===slot}
            let routeOK=verified && current(slot.request)==slot.pinnedRoute
            let final=(result == .open || result == .refused) && !routeOK ? ProbeResult.routeUnverified : result
            journal.add(final == .open ? .success : .info,"TCP \(format(slot.request.ip)): \(final); route=\(routeOK)")
            driver.finished(slot.request,result:final,route:routeOK)
        case .quarantine:quarantine(slot)
        }
    }
    private func quarantine(_ slot:Slot) {
        guard !closureUncertain else {return}
        closureUncertain=true;driver.suspendNewOperations()
        journal.add(.failure,"TCP chưa nhận xác nhận đóng NWConnection; khóa thao tác")
        for other in slots where other !== slot {other.stopped=true;apply(other.lifecycle.stop(),other)}
    }
    private func stop(_ q:Request) {
        guard let slot=slots.first(where:{$0.request==q}) else {return}
        slot.stopped=true
        slot.retryTask?.cancel();slot.retryTask=nil
        // Defer completion to avoid reentering AdapterDriver.flush.
        Task { @MainActor [weak self,weak slot] in
            guard let self,let slot,self.contains(slot) else {return}
            self.apply(slot.lifecycle.stop(),slot)
        }
    }
    func shutdown(){foreground(false)}
}
#endif
