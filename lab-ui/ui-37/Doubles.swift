import Foundation
protocol ObservableObject: AnyObject {}
@propertyWrapper struct Published<Value> {
    var wrappedValue: Value
}

@MainActor final class AppleDiscovery {
    static var fixture: AppleDiscovery?
    static var clock=0
    static var initialRecords:[Record]=[]
    static var testStore: ProfileStore!
    var inventory:[Record]
    var launched:[Request]=[], stopped:[Request]=[]
    let store: ProfileStore
    init(store: ProfileStore) {
        precondition(Self.testStore != nil)
        self.store=Self.testStore
        inventory=Self.initialRecords
        Self.fixture=self
    }
    static func now() -> Int { clock }
    lazy var driver=AdapterDriver(store:store,snapshot:{ [unowned self] in self.inventory },clock:{ Self.clock },launch:{ [unowned self] q in self.launched.append(q) },stop:{ [unowned self] q in self.stopped.append(q) })
    func foreground(_ value: Bool) { driver.foreground(value) }
    func records() -> [Record] { inventory }
    func finish(_ q: Request, _ result: ProbeResult, route:Bool=true) { driver.finished(q,result:result,route:route) }
}

@MainActor final class PrinterTCPClient {
    enum Event { case closed(PrintLifecycle35.Outcome), uncertain }
    var lifecycle=PrintLifecycle35()
    var jobs:[String]=[], cancels=0
    var rejectNext=false
    private var done:((Event)->Void)?
    func printTest(ip:String, completion:@escaping (Event)->Void) -> Bool {
        if rejectNext { rejectNext=false; return false }
        guard let id=lifecycle.begin(print:true) else { return false }
        precondition(lifecycle.ready(id) == .send)
        jobs.append(ip); done=completion; return true
    }
    func cancel() { cancels+=1; _=lifecycle.stop(lifecycle.token,abandoned:true) }
    func sent(success:Bool=true) { _=lifecycle.sent(lifecycle.token,success:success) }
    func close() { deliver(lifecycle.closed(lifecycle.token)) }
    func failClose() { deliver(lifecycle.closeDeadline(lifecycle.token)) }
    private func deliver(_ action:PrintLifecycle35.Action) {
        let event:Event
        switch action { case .closed(let value): event = .closed(value); case .uncertain: event = .uncertain; default: return }
        let f=done; done=nil; f?(event)
    }
}
