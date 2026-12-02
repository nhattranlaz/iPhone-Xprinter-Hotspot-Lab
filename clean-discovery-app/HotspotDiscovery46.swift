#if os(iOS)
import Darwin
import Foundation

// Task 53: bounded TCP recovery on the current clean-discovery target. Use the same dynamic
// BSD route candidate as provisioning; never require NWPath.availableInterfaces
// to list the hosted bridge. TCP probes contain no printer payload.
@MainActor final class AppleDiscovery {
    private let store: ProfileStore
    private let journal: ConnectionLog44
    private var ticker: Task<Void,Never>?
    private final class Slot {
        let request: Request
        var fd: Int32 = -1
        var cancelled = false
        let started: Int
        var attempts = 0
        var pinnedRoute: HostRoute?
        var retryTask: Task<Void,Never>?
        init(_ request: Request, now: Int) { self.request = request; started = now }
    }
    private var slots: [Slot] = []
    private(set) var closureUncertain = false
    init(store: ProfileStore, journal: ConnectionLog44) { self.store = store; self.journal=journal }
    static func now() -> Int { Int(ProcessInfo.processInfo.systemUptime * 1000) }
    private(set) lazy var driver = AdapterDriver(store:store,
        snapshot:{ [weak self] in self?.records() ?? [] }, clock:{ Self.now() },
        launch:{ [weak self] in self?.start($0) }, stop:{ [weak self] in self?.stop($0) })

    func foreground(_ value: Bool) {
        driver.foreground(value)
        if !value { ticker?.cancel(); ticker=nil; return }
        guard ticker == nil else { return }
        ticker=Task { @MainActor [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds:250_000_000) } catch { return }
                guard !Task.isCancelled, let self else { return }
                self.driver.tick()
            }
        }
    }
    func records() -> [Record] {
        let inventory=DarwinHostInventory.read()
        guard case .rows(let rows)=inventory else { return [] }
        let selected=AutoHotspotRoute42.select(inventory)
        return Array(Set(rows.map { row in
            let usable = selected.map { $0 == row.route && row.eligible } ?? false
            // Once one eligible private route is selected, unrelated rows cannot
            // poison saved-IP resolution. With no unique route, retain ambiguity.
            let unresolved=selected == nil && row.eligible && privateIP(row.route.address)
            return Record(index:Int(row.route.index),ip:format(row.route.address),mask:format(row.route.mask),
                kind:usable ? .local : (unresolved ? .unknown : .excluded),bound:usable)
        }))
    }
    private func current(_ q: Request) -> HostRoute? {
        guard let route=AutoHotspotRoute42.select(DarwinHostInventory.read()),
              Int(route.index)==q.index, route.address==q.source, route.peer(q.ip),
              q.port==9100, q.payload.isEmpty else { return nil }
        return route
    }
    private func endpoint(_ ip: UInt32, _ port: UInt16) -> sockaddr_in {
        var a=sockaddr_in()
        a.sin_len=UInt8(MemoryLayout<sockaddr_in>.size)
        a.sin_family=sa_family_t(AF_INET); a.sin_addr.s_addr=ip.bigEndian; a.sin_port=port.bigEndian
        return a
    }
    private func sourceMatches(_ slot: Slot) -> Bool {
        var a=sockaddr_in(), size=socklen_t(MemoryLayout<sockaddr_in>.size)
        let result=withUnsafeMutablePointer(to:&a) { p in
            p.withMemoryRebound(to:sockaddr.self,capacity:1) { getsockname(slot.fd,$0,&size) }
        }
        return result==0 && size>=socklen_t(MemoryLayout<sockaddr_in>.size) &&
            a.sin_family==sa_family_t(AF_INET) && a.sin_addr.s_addr==slot.request.source.bigEndian
    }
    private func peerMatches(_ slot: Slot) -> Bool {
        var a=sockaddr_in(), size=socklen_t(MemoryLayout<sockaddr_in>.size)
        let result=withUnsafeMutablePointer(to:&a) { p in
            p.withMemoryRebound(to:sockaddr.self,capacity:1) { getpeername(slot.fd,$0,&size) }
        }
        return result==0 && size>=socklen_t(MemoryLayout<sockaddr_in>.size) &&
            a.sin_family==sa_family_t(AF_INET) && a.sin_addr.s_addr==slot.request.ip.bigEndian &&
            a.sin_port==UInt16(slot.request.port).bigEndian
    }
    private func failure(_ slot:Slot, _ stage:String, _ code:Int32, _ fallback:ProbeResult) {
        journal.add(.failure,"TCP \(stage), errno=\(code)")
        if LocalAccess46.permissionRelated(code) {
            journal.add(.failure,"Hệ điều hành từ chối TCP; kiểm tra quyền Mạng cục bộ. Chưa xác định nguyên nhân quyền.")
            finish(slot,.denied,false)
        } else { finish(slot,fallback,false) }
    }
    private func start(_ q: Request) {
        let slot=Slot(q,now:Self.now()); slots.append(slot)
        Task { @MainActor [weak self, weak slot] in
            guard let self, let slot else { return }
            await self.run(slot)
        }
    }
    private func run(_ slot: Slot) async {
        let q=slot.request
        guard slots.contains(where:{$0===slot}) else { return }
        guard !slot.cancelled, Self.now()<q.deadline else { finish(slot,.timeout,false); return }
        guard !closureUncertain, slot.fd<0, let route=current(q),
              slot.pinnedRoute == nil || slot.pinnedRoute == route else { finish(slot,.routeUnverified,false); return }
        slot.pinnedRoute=route; slot.attempts+=1
        let fd=Darwin.socket(AF_INET,SOCK_STREAM,0)
        guard fd>=0 else { let code=errno; failure(slot,"socket",code,.timeout); return }
        slot.fd=fd
        var index=route.index
        guard setsockopt(fd,IPPROTO_IP,IP_BOUND_IF,&index,socklen_t(MemoryLayout<UInt32>.size))==0 else {
            let code=errno; failure(slot,"IP_BOUND_IF",code,.routeUnverified); return
        }
        let flags=fcntl(fd,F_GETFL)
        guard flags>=0, fcntl(fd,F_SETFL,flags | O_NONBLOCK)==0 else {
            let code=errno; failure(slot,"nonblocking",code,.routeUnverified); return
        }
        var local=endpoint(q.source,0)
        let bound=withUnsafePointer(to:&local) { p in
            p.withMemoryRebound(to:sockaddr.self,capacity:1) { Darwin.bind(fd,$0,socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        guard bound==0 else { let code=errno; failure(slot,"bind",code,.routeUnverified); return }
        guard sourceMatches(slot) else { journal.add(.failure,"TCP IP nguồn không khớp"); finish(slot,.routeUnverified,false); return }
        var remote=endpoint(q.ip,UInt16(q.port))
        let connected=withUnsafePointer(to:&remote) { p in
            p.withMemoryRebound(to:sockaddr.self,capacity:1) { Darwin.connect(fd,$0,socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        let code=connected==0 ? 0 : errno
        if code==0 { result(slot,code); return }
        guard code==EINPROGRESS || code==EALREADY || code==EWOULDBLOCK || code==EINTR else { result(slot,code); return }
        while !slot.cancelled && Self.now()<q.deadline {
            guard !closureUncertain, current(q)==route else { finish(slot,.routeUnverified,false); return }
            var event=pollfd(fd:fd,events:Int16(POLLOUT),revents:0)
            let count=Darwin.poll(&event,1,0)
            if count>0 {
                var error:Int32=0, len=socklen_t(MemoryLayout<Int32>.size)
                guard getsockopt(fd,SOL_SOCKET,SO_ERROR,&error,&len)==0 else {
                    let code=errno; failure(slot,"SO_ERROR",code,.timeout); return
                }
                result(slot,error); return
            }
            if count<0 && errno != EINTR {
                let code=errno; failure(slot,"poll",code,.timeout); return
            }
            do { try await Task.sleep(nanoseconds:25_000_000) } catch { break }
        }
        finish(slot,.timeout,false)
    }
    private func result(_ slot: Slot, _ code: Int32) {
        guard !slot.cancelled, Self.now()<slot.request.deadline else { finish(slot,.timeout,false); return }
        guard let route=current(slot.request), route==slot.pinnedRoute, sourceMatches(slot) else { finish(slot,.routeUnverified,false); return }
        let outcome=ReconnectPolicy53.classify(code)
        if code != 0 && code != ECONNREFUSED {
            journal.add(.failure,"TCP \(format(slot.request.ip)): errno=\(code), \(outcome), lần \(slot.attempts)")
        }
        if let delay=ReconnectPolicy53.retryDelay(result:outcome,code:code,attempts:slot.attempts,
            window:slot.request.deadline-slot.started,now:Self.now(),deadline:slot.request.deadline) {
            guard closeDescriptor(slot) else { return }
            journal.add(.info,"TCP \(format(slot.request.ip)): thử lại sau \(delay) ms trong cùng yêu cầu")
            slot.retryTask=Task { @MainActor [weak self, weak slot] in
                do { try await Task.sleep(nanoseconds:UInt64(delay)*1_000_000) } catch { }
                guard let self,let slot else { return }
                slot.retryTask=nil
                await self.run(slot)
            }
            return
        }
        switch outcome {
        case .open:
            let verified=peerMatches(slot)
            finish(slot,verified ? .open : .routeUnverified,verified)
        case .refused: finish(slot,.refused,true)
        case .denied: failure(slot,"connect",code,.timeout)
        case .unreachable:
            journal.add(.info,"TCP chưa tới được thiết bị; kiểm tra nguồn, kết nối Wi-Fi và IP hiện tại. Chưa xác định quyền mạng.")
            finish(slot,.unreachable,false)
        default: finish(slot,.timeout,false)
        }
    }
    // A new attempt must never overlap a previous descriptor or an uncertain close.
    private func closeDescriptor(_ slot: Slot) -> Bool {
        guard !closureUncertain else { return false }
        guard slot.fd>=0 else { return true }
        let fd=slot.fd; slot.fd = -1
        guard Darwin.close(fd)==0 else {
            let code=errno; journal.add(.failure,"TCP close errno=\(code)")
            closureUncertain=true; driver.suspendNewOperations()
            for other in slots { other.cancelled=true; other.retryTask?.cancel() }
            return false
        }
        return true
    }
    private func finish(_ slot: Slot, _ outcome: ProbeResult, _ verified: Bool) {
        guard slots.contains(where:{$0===slot}) else { return }
        slot.retryTask?.cancel(); slot.retryTask=nil
        // Close other owned descriptors even after a different slot failed to close.
        if closureUncertain {
            if slot.fd>=0 {
                let fd=slot.fd; slot.fd = -1
                if Darwin.close(fd) != 0 { journal.add(.failure,"TCP close errno=\(errno)") }
            }
            return // no false completion after uncertain closure
        }
        guard closeDescriptor(slot) else { return }
        slots.removeAll{$0===slot}
        journal.add(outcome == .open ? .success : .info,"TCP \(format(slot.request.ip)): \(outcome); route=\(verified)")
        driver.finished(slot.request,result:outcome,route:verified)
    }
    private func stop(_ q: Request) {
        if let slot=slots.first(where:{$0.request==q}) { slot.cancelled=true; slot.retryTask?.cancel() }
    }
    func shutdown() { foreground(false) }
}
#endif
