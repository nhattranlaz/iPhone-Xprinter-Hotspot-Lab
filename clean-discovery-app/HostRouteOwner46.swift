import Foundation

// The old owner is retained for historical tests. This owner serializes all
// session I/O, route inventory and timer work off the UI actor. Callers get
// immutable snapshots and never access the transport concurrently.
final class HostRouteOwner46 {
    private let executor=SerialExecutor46()
    private let session: HostSession
    private let inventory: () -> HostInventory
    private let clock: () -> Int64
    private var timer: DispatchSourceTimer?
    private var target: HostRoute?
    private var generation: UInt64=0
    private var foreground=false
    private var current=HostUpdate(status:.idle,response:nil,sentCount:0)
    init(udp: HostUDP, inventory: @escaping () -> HostInventory,
         clock: @escaping () -> Int64 = { Int64(DispatchTime.now().uptimeNanoseconds / 1_000_000) }) {
        session=HostSession(udp:udp); self.inventory=inventory; self.clock=clock
    }
    var update: HostUpdate { executor.sync { current } }
    var active: Bool { executor.sync { session.active } }
    func setForeground(_ value: Bool) {
        executor.sync {
            foreground=value
            if !value { _=cancelOnQueue() }
        }
    }
    @discardableResult func start(version:WireVersion, verifiedTarget:HostRoute?, makePlan:(Int)throws->WirePlan)->HostUpdate {
        // Build on the calling context: do not run a UI-isolated closure on the worker.
        // Only transient length plans cross the queue boundary, no password closure.
        let available=executor.sync { foreground && !session.active && current.status != .failed(.close) }
        guard available else {
            return executor.sync {
                if current.status == .failed(.close) { return current }
                if session.active { return HostUpdate(status:.failed(.busy),response:nil,sentCount:current.sentCount) }
                current=HostUpdate(status:.cancelled,response:nil,sentCount:0); return current
            }
        }
        let plans=(0...(version == .v2 ? 3 : 0)).map { mark in Result { try makePlan(mark) } }
        return executor.sync {
            guard foreground else { current=HostUpdate(status:.cancelled,response:nil,sentCount:0); return current }
            guard !session.active else { return HostUpdate(status:.failed(.busy),response:nil,sentCount:current.sentCount) }
            guard current.status != .failed(.close) else { return current }
            let resolution=HostRouteResolver.resolve(inventory(),verifiedTarget:verifiedTarget)
            guard let route=resolution.route, SubnetBroadcast46.address(ip:route.address,mask:route.mask) != nil else {
                current=HostUpdate(status:.failed(.route),response:nil,sentCount:0); return current
            }
            current=session.start(version:version,route:route,now:clock()) { mark in try plans[mark].get() }
            guard session.active else { return current }
            target=route; generation &+= 1; let id=generation
            let source=DispatchSource.makeTimerSource(queue:executor.queue)
            source.schedule(deadline:.now() + .milliseconds(2),repeating:.milliseconds(2),leeway:.milliseconds(0))
            source.setEventHandler { [weak self] in
                guard let self, self.generation==id, self.session.active else { return }
                self.tickOnQueue()
            }
            timer=source; source.resume()
            return current
        }
    }
    private func stopOnQueue() {
        generation &+= 1; timer?.cancel(); timer=nil; target=nil
    }
    private func tickOnQueue() {
        let route=HostRouteResolver.resolve(inventory(),verifiedTarget:target).route
        current=session.poll(now:clock(),currentRoute:route)
        if !session.active { stopOnQueue() }
    }
    private func cancelOnQueue()->HostUpdate {
        stopOnQueue()
        if session.active { current=session.cancel() }
        return current
    }
    @discardableResult func cancel()->HostUpdate { executor.sync { cancelOnQueue() } }
    deinit { executor.sync { _=cancelOnQueue() } }
}
