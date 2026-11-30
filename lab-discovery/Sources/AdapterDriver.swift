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
    private var running: [Request] = [], stopping: [Request] = []
    private var sent: [Request] = []
    private(set) var storageError = false
    init(store: ProfileStore, snapshot: @escaping () -> [Record], clock: @escaping () -> Int,
         launch: @escaping (Request) -> Void, stop: @escaping (Request) -> Void) {
        self.store=store; self.snapshot=snapshot; self.clock=clock; self.launch=launch; self.stop=stop
        self.machine=Machine(profile:store.load())
    }
    private func current() -> Context? { try? resolve(snapshot(),selection:selected).get() }
    func foreground(_ value: Bool) {
        foregrounded=value
        if !value { consent=nil; reconnect=false; selected=nil; machine.background(); flush() }
    }
    // authorized is explicit user consent for this local context, NOT iOS permission.
    func search(authorized: Bool, selection: Record? = nil) {
        guard authorized, foregrounded, !busy, running.isEmpty else { return }
        selected=selection
        guard let c=current() else { consent=nil; reconnect=false; machine.networkChanged(now:clock()); flush(); return }
        consent=c; reconnect=true; startIfPossible()
    }
    private func startIfPossible() {
        guard foregrounded,!busy,reconnect,running.isEmpty,clock() >= machine.retryAfter else { return }
        guard let c=current(),c==consent else { consent=nil; reconnect=false; return }
        reconnect=false; sent=[]
        machine.start(c,now:clock(),authorized:false,permissionSweep:true); flush()
    }
    func pathChanged() {
        guard foregrounded else { return }
        reconnect = consent != nil
        machine.networkChanged(now:clock()); flush()
    }
    func permissionRevoked() { reconnect=false; consent=nil; machine.permissionRevoked(); flush() }
    func cancel() { reconnect=false; consent=nil; machine.cancel(); flush() }
    func setPrintBusy(_ value: Bool) {
        busy=value; machine.printBusy=value
        if value { reconnect=false; machine.cancel(); flush() }
    }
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
        guard foregrounded,!busy,consent != nil,current()==consent else { return }
        for q in machine.requests where q.epoch==machine.epoch && machine.active.contains(q.ip) && !sent.contains(q) {
            guard running.count < 16 else { break }
            sent.append(q); running.append(q); launch(q)
        }
    }
}
