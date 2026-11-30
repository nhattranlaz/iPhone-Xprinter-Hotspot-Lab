#if os(iOS) && canImport(Network)
import Foundation
import Darwin
import Network

// Build on iOS with XPLInterface.h in the bridging header and XPLInterface.c
// in the new target. No numeric ioctl constants or interface name heuristics.
@MainActor final class AppleDiscovery {
    private let store: ProfileStore
    private var monitor: NWPathMonitor?, path: NWPath?, ticker: Task<Void,Never>?
    private var monitorEpoch: UInt64 = 0
    private final class Slot {
        let request: Request; let connection: NWConnection
        var timer: Task<Void,Never>?, outcome: (ProbeResult,Bool)?
        init(_ request: Request, _ connection: NWConnection) { self.request=request; self.connection=connection }
    }
    private var slots: [Slot] = []
    init(store: ProfileStore) { self.store=store }
    static func now() -> Int { Int(ProcessInfo.processInfo.systemUptime * 1000) }
    private(set) lazy var driver = AdapterDriver(store:store,
        snapshot:{ [weak self] in self?.records() ?? [] }, clock:{ Self.now() },
        launch:{ [weak self] in self?.start($0) }, stop:{ [weak self] in self?.stop($0) })
    func foreground(_ value: Bool) {
        driver.foreground(value)
        if !value { monitorEpoch &+= 1; monitor?.cancel(); monitor=nil; path=nil; ticker?.cancel(); ticker=nil; return }
        guard monitor == nil else { return }
        monitorEpoch &+= 1; let generation=monitorEpoch
        let m=NWPathMonitor(); monitor=m
        m.pathUpdateHandler={ [weak self] p in
            Task { @MainActor in
                guard let self, self.monitorEpoch==generation else { return }
                let changed=self.path != nil && self.path != p
                self.path=p
                if changed { self.driver.pathChanged() }
            }
        }
        m.start(queue:.main)
        ticker=Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds:250_000_000)
                guard !Task.isCancelled, let self else { return }
                self.driver.tick()
            }
        }
    }
    // The monitor is an inventory hint only, never proof of the used route.
    func records() -> [Record] {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head)==0, let first=head else { return [] }
        defer { freeifaddrs(first) }
        var out:[Record]=[], cursor:UnsafeMutablePointer<ifaddrs>?=first
        while let p=cursor {
            let a=p.pointee; cursor=a.ifa_next
            guard let namePtr=a.ifa_name, let address=a.ifa_addr, address.pointee.sa_family==sa_family_t(AF_INET),
                  let mask=a.ifa_netmask, let ip=ipv4(address), let netmask=ipv4(mask) else { continue }
            let name=String(cString:namePtr), index=Int(if_nametoindex(namePtr)), flags=a.ifa_flags
            let eligible = (flags & UInt32(IFF_UP)) != 0 && (flags & UInt32(IFF_BROADCAST)) != 0 && (flags & UInt32(IFF_LOOPBACK | IFF_POINTOPOINT)) == 0
            let function=eligible ? xpl_interface_kind(namePtr) : 2
            let iface=path?.availableInterfaces.first { $0.index==index && $0.name==name }
            let kind:Kind = function==1 ? .local : (function==2 ? .excluded : .unknown)
            let bound = iface.map { $0.type != .cellular && $0.type != .loopback } ?? false
            out.append(Record(index:index,ip:ip,mask:netmask,kind:kind,bound:bound))
        }
        return out
    }
    private func ipv4(_ ptr:UnsafeMutablePointer<sockaddr>) -> String? {
        guard ptr.pointee.sa_family==sa_family_t(AF_INET), Int(ptr.pointee.sa_len)>=MemoryLayout<sockaddr_in>.size else { return nil }
        return ptr.withMemoryRebound(to:sockaddr_in.self,capacity:1) { format(UInt32(bigEndian:$0.pointee.sin_addr.s_addr)) }
    }
    private func start(_ q: Request) {
        let matches=records().filter { $0.index==q.index && parse($0.ip)==q.source && $0.kind == .local && $0.bound }
        guard matches.count==1, let context=try? resolve(records(),selection:matches[0]).get(), context.peers.contains(q.ip),
              let iface=path?.availableInterfaces.first(where:{$0.index==q.index}),
              iface.type != .cellular, iface.type != .loopback,
              let local=IPv4Address(format(q.source)), let remote=IPv4Address(format(q.ip)),
              let port=NWEndpoint.Port(rawValue:UInt16(q.port)), q.payload.isEmpty else {
            Task { @MainActor [weak self] in self?.driver.finished(q,result:.routeUnverified,route:false) }; return
        }
        let params=NWParameters.tcp
        params.requiredInterface=iface; params.requiredLocalEndpoint = .hostPort(host:.ipv4(local),port:.any)
        params.prohibitedInterfaceTypes=[.cellular,.loopback]
        let c=NWConnection(host:.ipv4(remote),port:port,using:params), slot=Slot(q,c)
        slots.append(slot)
        c.stateUpdateHandler={ [weak self] state in Task { @MainActor in self?.event(q,state) } }
        c.start(queue:.main)
        slot.timer=Task { @MainActor [weak self] in
            let remaining=max(0,q.deadline-Self.now())
            try? await Task.sleep(nanoseconds:UInt64(remaining)*1_000_000)
            guard !Task.isCancelled, let self, let s=self.find(q) else { return }
            let denied=s.connection.currentPath?.unsatisfiedReason == .localNetworkDenied
            self.finish(s,denied ? .denied : .timeout,false)
        }
    }
    private func find(_ q:Request) -> Slot? { slots.first { $0.request==q } }
    private func route(_ s:Slot) -> Bool {
        let q=s.request
        guard let p=s.connection.currentPath, p.status == .satisfied,
              !p.usesInterfaceType(.cellular), p.availableInterfaces.contains(where:{$0.index==q.index}),
              case let .hostPort(l,_)?=p.localEndpoint, case let .hostPort(r,port)?=p.remoteEndpoint,
              case let .ipv4(a)=l, case let .ipv4(b)=r else { return false }
        return a==IPv4Address(format(q.source)) && b==IPv4Address(format(q.ip)) && port.rawValue==UInt16(q.port)
    }
    private func event(_ q:Request,_ state:NWConnection.State) {
        guard let s=find(q) else { return }
        if case .cancelled=state {
            let result=s.outcome ?? (.timeout,false)
            s.timer?.cancel(); s.connection.stateUpdateHandler=nil; slots.removeAll{$0===s}
            driver.finished(q,result:result.0,route:result.1); return
        }
        guard s.outcome==nil else { return }
        switch state {
        case .ready: let ok=route(s); finish(s,ok ? .open : .routeUnverified,ok)
        case .failed(let e):
            if s.connection.currentPath?.unsatisfiedReason == .localNetworkDenied { finish(s,.denied,false) }
            else if case .posix(.ECONNREFUSED)=e, route(s) { finish(s,.refused,true) }
            else { finish(s,.timeout,false) }
        case .waiting: break // allow the permission alert or path change to resolve until deadline
        default: break
        }
    }
    private func finish(_ s:Slot,_ result:ProbeResult,_ verified:Bool) {
        guard s.outcome==nil else { return }
        s.outcome=(result,verified); s.timer?.cancel(); s.connection.forceCancel()
        // Do not acknowledge closure until .cancelled arrives; fail closed if absent.
    }
    private func stop(_ q:Request) { if let s=find(q) { finish(s,.timeout,false) } }
    // Explicit teardown by owner of this adapter; no print or provisioning side effects.
    func shutdown() { foreground(false) }
}
#endif
