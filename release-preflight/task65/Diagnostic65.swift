import Foundation

// Isolated research contract; never an app print or provisioning authorization.
protocol DiagnosticUDP65: AnyObject {
    func open(route: HostRoute) throws
    func find() throws
    func receive() throws -> HostPacket?
    func close() throws
}
enum DiagnosticStatus65: Equatable {
    case idle, waiting, rejected, complete, cancelled, routeChanged, clockError, limit, transportError, quarantined
}
struct DiagnosticScope65: Equatable {
    let route: HostRoute
    let context: Context
    static func select(_ inventory: HostInventory, _ records: [Record]) -> Self? {
        guard let route=AutoHotspotRoute42.select(inventory),
              case .success(let c)=resolve(records), c.index==Int(route.index), c.source==route.address,
              SubnetBroadcast46.address(ip:route.address,mask:route.mask)==c.broadcast,
              c.network==(route.address & route.mask) else { return nil }
        return Self(route:route,context:c)
    }
}
// All calls on the main actor; reuse the single runtime UDP owner token,
// always end with .stopped (never provisioning handoff). Caller must share the
// same RuntimeOwnership34 across all operations. Not linked to the app target.
@MainActor final class DiagnosticSession65 {
    private let transport: DiagnosticUDP65
    private var token: UInt64?, scope: DiagnosticScope65?, began=0, last=0, seen=0
    private var pending=Set<ResearchReply64>()
    private(set) var replies=[ResearchReply64]()
    private(set) var status: DiagnosticStatus65 = .idle
    init(_ transport: DiagnosticUDP65) { self.transport=transport }
    // Research budget, not a vendor timing guarantee. No retransmission.
    static let duration=3000, packetCap=32, batch=8
    @discardableResult func start(approved: Bool, drained: Bool, scope candidate: DiagnosticScope65?, now: Int, owner: inout RuntimeOwnership34) -> Bool {
        guard token==nil, status != .quarantined else { return false }
        replies=[]; pending=[]; seen=0
        guard approved, let candidate, now>=0, now<=Int.max-Self.duration,
              let id=owner.beginProvision(drained:drained) else { status = .rejected; return false }
        token=id; scope=candidate; began=now; last=now; status = .waiting
        do { try transport.open(route:candidate.route); try transport.find(); return true }
        catch { finish(.transportError,owner:&owner); return false }
    }
    func poll(scope current: DiagnosticScope65?, now: Int, owner: inout RuntimeOwnership34) {
        guard let id=token else { return }
        guard owner.foreground, owner.phase == .udp(id) else { finish(.cancelled,owner:&owner); return }
        guard let scope, current==scope else { finish(.routeChanged,owner:&owner); return }
        guard now>=last else { finish(.clockError,owner:&owner); return }; last=now
        if now-began>=Self.duration { finish(.complete,owner:&owner); return }
        do {
            for _ in 0..<Self.batch {
                guard let packet=try transport.receive() else { return }
                seen+=1
                // Cap is fail-closed rather than returning an incomplete set.
                guard seen<Self.packetCap else { finish(.limit,owner:&owner); return }
                guard packet.port==9000, let reply=ResearchReply64.decode(packet.bytes,source:packet.source,context:scope.context) else { continue }
                pending.insert(reply)
            }
        } catch { finish(.transportError,owner:&owner) }
    }
    func cancel(owner: inout RuntimeOwnership34) { if token != nil { finish(.cancelled,owner:&owner) } }
    private func finish(_ result: DiagnosticStatus65, owner: inout RuntimeOwnership34) {
        guard let id=token else { return }
        token=nil; scope=nil; replies=[]
        do {
            try transport.close()
            owner.endProvision(id,terminal:.stopped,closed:true)
            status=result
            if result == .complete { replies=pending.sorted { if $0.ip != $1.ip { return $0.ip < $1.ip }; return $0.mac.lexicographicallyPrecedes($1.mac) } }
        } catch {
            owner.endProvision(id,terminal:.closeUncertain,closed:false)
            status = .quarantined
        }
        pending=[]
    }
}
