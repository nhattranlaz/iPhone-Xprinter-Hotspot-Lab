import Foundation

// All callbacks and transitions run on the main actor. Transport must report
// finished exactly once, only after its connection is closed. No print API.
@MainActor final class AdapterDriver {
    private(set) var machine: Machine
    var state: State { machine.state }
    private let store: ProfileStore
    private let snapshot: () -> [Record]
    private let clock: () -> Int
    private let launch: (Request) -> Void
    private let stop: (Request) -> Void
    private var foregrounded = false, consent: Context?, selected: Record?
    private var reconnect = false, busy = false
    private var ownershipBlocked = false
    private var savedProbeOnly = false
    private var interactiveSearch = false
    private var startupResumeConsumed = false
    // A transport with uncertain closure may not be followed by a new probe.
    // Preserve already-confirmed profile; prevent path-change reconnect too.
    func suspendNewOperations() { ownershipBlocked=true; reconnect=false }
    private var trial: (epoch: UInt64, ip: UInt32, reprint: Bool)?
    private var manualTarget: UInt32?
    private var running: [Request] = [], stopping: [Request] = []
    private var sent: [Request] = []
    private(set) var storageError = false
    init(store: ProfileStore, snapshot: @escaping () -> [Record], clock: @escaping () -> Int,
         launch: @escaping (Request) -> Void, stop: @escaping (Request) -> Void) {
        self.store=store; self.snapshot=snapshot; self.clock=clock; self.launch=launch; self.stop=stop
        self.machine=Machine(profile:store.load())
    }
    // Provisioning shares the same owner and may never run beside TCP probes/printing.
    var hasDiscoveryWork: Bool { !running.isEmpty || !stopping.isEmpty || reconnect || !machine.active.isEmpty }
    var provisioningIdle: Bool { foregrounded && !ownershipBlocked && !busy && trial == nil && !hasDiscoveryWork }
    // Explicit first-join lab option does not require a responding TCP peer.
    // A denied permission, active probe, incomplete ordinary search, candidate,
    // or outstanding close still blocks it. Route validation is independent.
    var firstJoinEligible: Bool {
        provisioningIdle && manualTarget == nil && machine.candidates.isEmpty &&
        [.idle, .cancelled, .noCandidate, .permissionUnknown, .routeUnverified].contains(machine.state)
    }
    var provisioningContext: Context? {
        guard provisioningIdle, machine.state == .noCandidate, manualTarget == nil,
              let c = consent, current() == c else { return nil }
        return c
    }
    private func current() -> Context? { try? resolve(snapshot(),selection:selected).get() }
    func foreground(_ value: Bool) {
        if foregrounded && !value { startupResumeConsumed=false }
        foregrounded=value
        if !value { consent=nil; reconnect=false; selected=nil; machine.background(); flush() }
    }
    // authorized is explicit user consent for this local context, NOT iOS permission.
    @discardableResult func search(authorized: Bool, selection: Record? = nil, manualIP: String? = nil, interactive: Bool = false) -> Bool {
        guard authorized, foregrounded, !ownershipBlocked, !busy, running.isEmpty,
              !interactive || clock() >= machine.retryAfter else { return false }
        savedProbeOnly=false; interactiveSearch=interactive; selected=selection
        guard let c=current() else { consent=nil; reconnect=false; machine.networkChanged(now:clock()); flush(); return false }
        if let manualIP {
            guard let ip=parse(manualIP), c.peers.contains(ip) else { consent=nil; reconnect=false; machine.cancel(); flush(); return false }
            manualTarget=ip
        } else { manualTarget=nil }
        let before=machine.epoch
        consent=c; reconnect=true; startIfPossible()
        // Explicit print intent may only bind to a newly started generation.
        if interactive && machine.epoch==before { reconnect=false; consent=nil; return false }
        return true
    }
    // One explicit-owner-authorized startup probe of the saved IP only. A saved
    // IP is a hint, never printer identity; the caller owns the one-shot window.
    var canResumeSavedCandidate: Bool {
        guard provisioningIdle, !storageError, !startupResumeConsumed, consent == nil,
              machine.state != .permissionRequired, let host=machine.profile?.host,
              let context=try? resolve(snapshot()).get() else { return false }
        return context.peers.contains(host)
    }
    @discardableResult func resumeSavedCandidate() -> Bool {
        guard canResumeSavedCandidate, let host=machine.profile?.host,
              let context=try? resolve(snapshot()).get(), context.peers.contains(host) else { return false }
        selected=nil; manualTarget=host; consent=context; savedProbeOnly=true; startupResumeConsumed=true; interactiveSearch=false
        reconnect=true; startIfPossible(); return true
    }
    private func startIfPossible() {
        guard foregrounded,!ownershipBlocked,!busy,reconnect,running.isEmpty,clock() >= machine.retryAfter else { return }
        guard let c=current(),c==consent else { consent=nil; reconnect=false; return }
        reconnect=false; sent=[]
        machine.start(c,now:clock(),authorized:false,permissionSweep:true,target:manualTarget,interactive:interactiveSearch); flush()
    }
    func pathChanged() {
        guard foregrounded else { return }
        interactiveSearch=false
        if savedProbeOnly { consent=nil; reconnect=false; savedProbeOnly=false }
        else { reconnect = !ownershipBlocked && consent != nil }
        machine.networkChanged(now:clock()); flush()
    }
    func permissionRevoked() { reconnect=false; consent=nil; machine.permissionRevoked(); flush() }
    func cancel() { reconnect=false; consent=nil; machine.cancel(); flush() }
    #if !os(iOS)
    // Historical test helper. The iOS app uses beginTrial/finishTrial/abortTrialAfterClose.
    func setPrintBusy(_ value: Bool) {
        busy=value; machine.printBusy=value
        if value { reconnect=false; machine.cancel(); flush() }
    }
    #endif
    func tick() {
        if foregrounded, let c=consent, current() != c { consent=nil; reconnect=false; machine.networkChanged(now:clock()) }
        machine.tick(clock()); flush(); startIfPossible()
    }
    func finished(_ q: Request,result: ProbeResult,route: Bool) {
        guard let i=running.firstIndex(of:q) else { return }
        running.remove(at:i); stopping.removeAll{$0==q}
        let old=machine.profile
        if current() != consent && foregrounded && consent != nil {
            consent=nil; reconnect=false; machine.networkChanged(now:clock())
        }
        machine.complete(epoch:q.epoch,ip:q.ip,result:result,route:route,now:clock())
        machine.closed(q)
        if machine.state == .permissionRequired { consent=nil; reconnect=false }
        persistIfChanged(old); flush(); startIfPossible()
    }
    func confirm(epoch: UInt64,ip: UInt32,paper: Bool) -> Bool {
        guard foregrounded,!busy,consent != nil,current()==consent else { return false }
        let old=machine.profile
        let ok=machine.confirm(epoch:epoch,ip,paper:paper,now:clock()); persistIfChanged(old); flush(); return ok && !storageError
    }
    // Explicit test print only after the search and all probe closures finish.
    // The current app calls finish/abort only after confirmed transport closure.
    func beginTrial(epoch: UInt64, ip: UInt32) -> Bool {
        guard foregrounded,!ownershipBlocked,!busy,trial==nil,running.isEmpty,consent != nil,current()==consent else { return false }
        let reprint=machine.epoch==epoch && machine.handoff(now:clock())==ip && !storageError
        guard reprint || machine.eligibleCandidate(epoch:epoch,ip:ip,now:clock()) else { return false }
        trial=(epoch,ip,reprint); busy=true; machine.printBusy=true; reconnect=false
        return true
    }
    func finishTrial(epoch: UInt64, ip: UInt32, sent: Bool, paper: Bool) -> Bool {
        guard let t=trial,t.epoch==epoch,t.ip==ip,sent,paper else { return false }
        trial=nil; busy=false; machine.printBusy=false; reconnect=false
        // Route/lifecycle drift invalidates proof, even if paper was produced.
        guard foregrounded,consent != nil,current()==consent,machine.epoch==epoch else { return false }
        if t.reprint { return !storageError && machine.handoff(now:clock())==ip }
        return confirm(epoch:epoch,ip:ip,paper:true)
    }
    // Called only by the print owner after proven closure (or rejection before open).
    // Never save a profile or resume a stale reconnect from an unconfirmed print.
    func abortTrialAfterClose(epoch: UInt64, ip: UInt32) {
        guard let t=trial,t.epoch==epoch,t.ip==ip else { return }
        trial=nil; busy=false; machine.printBusy=false
        consent=nil; reconnect=false; machine.cancel(); flush()
    }
    // No public vendor identity protocol wired in this phase.
    func handoff() -> UInt32? {
        guard foregrounded,!busy,!storageError,consent != nil,current()==consent else { return nil }
        return machine.handoff(now:clock())
    }
    private func persistIfChanged(_ old: Profile?) {
        guard old != machine.profile || storageError else { return }
        do { try store.save(machine.profile); storageError=false }
        catch { storageError=true }
    }
    private func flush() {
        for q in machine.cancellations {
            if running.contains(q) { if !stopping.contains(q) { stopping.append(q); stop(q) } }
            else { machine.closed(q) }
        }
        guard foregrounded,!ownershipBlocked,!busy,consent != nil,current()==consent else { return }
        for q in machine.requests where q.epoch==machine.epoch && machine.active.contains(q.ip) && !sent.contains(q) {
            guard running.count < 16 else { break }
            sent.append(q); running.append(q); launch(q)
        }
    }
}
