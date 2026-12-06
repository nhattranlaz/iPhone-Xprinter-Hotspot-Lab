import SwiftUI
import Combine
import Foundation
import UIKit
import Security

@main @MainActor struct CleanDiscoveryApp: App {
    var body: some Scene { WindowGroup { DiscoveryScreen() } }
}

@MainActor final class LabScreenModel: ObservableObject {
    let printer = PrinterTCPClient() // identical print bytes; explicit closure callback
    private let discovery: AppleDiscovery?
    // Task66: source-level release gate. No settings/UI override.
    private static let diagnosticLiveApproved = false
    private let diagnostic: DiagnosticSession65?
    private var diagnosticPending=false
    private let profileStore: ProfileStore?
    // Owner task 50 authorizes one explicit V1 provisioning attempt.
    private var hostOwner: HostRouteOwner46?
    private let journal=ConnectionLog44()
    @Published private(set) var logEntries: [ConnectionLog44.Entry] = []
    @Published private(set) var ipDraft=""
    private var explicitIP: UInt32?
    // Only a deliberate edit/selection by the owner authorizes a test print.
    // It is not machine identity. Programmatic prefill never authorizes a print.
    func chooseIP(_ value: String) {
        ipDraft=value
        explicitIP=parse(value.trimmingCharacters(in:.whitespacesAndNewlines))
        autoPrintIntent.cancel()
    }
    private var lastCandidateEpoch: UInt64?
    private var autoPrintIntent=AutoPrintIntent61()
    private var lastScanState: State?
    private var lastScanEpoch: UInt64?
    private var lastExamined = -1
    private var lastSent = -1
    private var lastSendLog = 0
    private var provisionStarted = 0
    private var credentialLoadAttempted=false
    var savedIP: String? { profileStore?.load().map { format($0.host) } }
    @Published private(set) var firstPrintSeries = FirstPrintSeries71()
    func copiedLog() -> String {
        journal.copyText() + "\n--- FIRST PRINT SERIES ---\n" + firstPrintSeries.logRows.joined(separator: "\n---\n")
    }
    func markFirstPrintSeries() {
        guard foregrounded, !operationsBlocked, trial == nil, ownership.idle, discoveryDrained else { return }
        guard firstPrintSeries.mark(now: ProcessInfo.processInfo.systemUptime) else { return }
        record(.info,"Đánh dấu đầu phiên kiểm thử; chưa gửi lệnh in.")
    }
    private func syncLog() { if logEntries != journal.entries { logEntries=journal.entries } }
    private func record(_ level: ConnectionLog44.Level, _ message: String) {
        journal.add(level,message); syncLog()
    }
    func restoreCredentials() -> WiFiKeychain44.Credentials? {
        guard !credentialLoadAttempted else { return nil }
        let (value,status)=WiFiKeychain44.load()
        if status==errSecSuccess || status==errSecItemNotFound { credentialLoadAttempted=true }
        if status==errSecSuccess { record(.success,"Đã đọc cấu hình từ Keychain") }
        else if status != errSecItemNotFound { record(.failure,"Keychain đọc: mã \(status)") }
        return value
    }
    private func logRoute(_ route: HostRoute) {
        let name: String
        if case .rows(let rows)=DarwinHostInventory.read() {
            name=rows.first(where:{$0.route==route})?.name ?? "unknown"
        } else { name="unknown" }
        let safeName=String(name.filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0=="_" || $0=="-") }.prefix(32))
        record(.info,"Interface \(safeName) #\(route.index), IPv4 \(format(route.address))/\(route.mask.nonzeroBitCount), mask \(format(route.mask))")
    }
    private var ownership=RuntimeOwnership34()
    private var runtimeToken: UInt64?
    private var runtimeTarget: HostRoute?
    private var pendingSSID: String?
    private var foregrounded = false
    private var startupResumeUntil: Int?
    @Published private(set) var experimentBusy = false
    @Published private(set) var discoveryBusy = false
    @Published private(set) var operationsBlocked = false
    @Published private(set) var provisionResult: ProvisionResult33?
    @Published private(set) var machine = Machine(profile:nil)
    @Published private(set) var records: [Record] = []
    @Published private(set) var readyIP: String?
    @Published private(set) var message = "Chưa kết nối máy in"
    @Published private(set) var trial: Trial?
    private enum PrintStage { case idle, sending, awaitingPaper, abandoned, quarantined }
    @Published private var printStage: PrintStage = .idle
    var sent: Bool { printStage == .awaitingPaper }
    @Published private(set) var storageError = false
    struct Trial { let epoch: UInt64; let ip: UInt32 }
    init(diagnosticTransport: DiagnosticUDP65? = nil) {
        #if os(iOS)
        diagnostic=Self.diagnosticLiveApproved ? DiagnosticSession65(DarwinDiagnostic65()) : nil
        #else
        diagnostic=diagnosticTransport.map { DiagnosticSession65($0) }
        #endif
        do {
            let root=try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
            let folder=root.appendingPathComponent("CleanDiscovery",isDirectory:true)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            let store=ProfileStore(url:folder.appendingPathComponent("printer-profile.json"))
            profileStore=store
            discovery=AppleDiscovery(store:store,journal:journal)
        } catch { profileStore=nil; discovery=nil; message="Không mở được nơi lưu cấu hình. Không dò hoặc in thử."; storageError=true }
        ipDraft=savedIP ?? ""
        if storageError { record(.failure,"Không mở được nơi lưu hồ sơ máy in") }
    }
    private var discoveryDrained: Bool { discovery?.driver.provisioningIdle ?? true }
    private var releaseAuthorized: Bool { true } // source authorization only; not a release
    private func verifiedTarget() -> HostRoute? { AutoHotspotRoute42.select(DarwinHostInventory.read()) }
    private func publishOwnership() {
        experimentBusy=ownership.provisionBusy
        if ownership.phase == .quarantined {
            operationsBlocked=true
            discovery?.driver.suspendNewOperations()
        }
    }
    func foreground(_ value: Bool) {
        if value && !foregrounded {
            ipDraft=savedIP ?? ""
            if discovery?.driver.machine.profile != nil { startupResumeUntil=AppleDiscovery.now()+5000 }
        }
        if !value { startupResumeUntil=nil; explicitIP=nil; autoPrintIntent.cancel() }
        foregrounded=value
        ownership.setForeground(value)
        if !value { cancelExperiment(); cancelPrintForLifecycle() }
        hostOwner?.setForeground(value)
        discovery?.foreground(value); refresh()
    }
    func submitProvision(ssid: String, password: String) {
        startupResumeUntil=nil
        explicitIP=nil
        autoPrintIntent.cancel()
        ownership.finishDiscovery(drained:discoveryDrained)
        guard !operationsBlocked else { return }
        guard ownership.idle, discoveryDrained, trial == nil else {
            if !ownership.provisionBusy { provisionResult = .rejected(.busy) }
            return
        }
        record(.info,"Bắt đầu cấp Wi-Fi; quyền Mạng cục bộ chưa xác định")
        guard ProvisionFormPolicy.validFields(ssid:ssid,password:password) else {
            provisionResult = .rejected(.invalidFields); message="Kiểm tra tên Wi-Fi và mật khẩu."; record(.failure,message); return
        }
        record(.success,"SSID và mật khẩu hợp lệ về định dạng")
        credentialLoadAttempted=true
        let keyStatus=WiFiKeychain44.save(ssid:ssid,password:password)
        if keyStatus==errSecSuccess { record(.success,"Đã lưu cấu hình vào Keychain") }
        else { record(.failure,"Keychain lưu: mã \(keyStatus)") }
        let target=verifiedTarget()
        if let target { logRoute(target) }
        else {
            switch DarwinHostInventory.read() {
            case .unavailable(let code): record(.failure,"getifaddrs errno=\(code)")
            case .rows(let rows): record(.failure,"Không xác định được một interface phù hợp; \(rows.filter{$0.eligible}.count) dòng có cờ phù hợp")
            }
        }
        if target != nil && hostOwner == nil {
            hostOwner=HostRouteOwner46(udp:DarwinHostUDP(journal:journal),inventory:DarwinHostInventory.read)
            hostOwner?.setForeground(foregrounded)
        }
        let decision=ProvisionDecision33.evaluate(ssid:ssid,password:password,active:foregrounded,busy:false,
            releaseAuthorized:releaseAuthorized,targetVerified:target?.valid == true,
            ownerAvailable:hostOwner != nil)
        guard decision == .ready, let target, let hostOwner else {
            provisionResult = .rejected(decision); message=provisionResult?.message ?? "Không thể cấp Wi-Fi"; record(.failure,"Từ chối cấp Wi-Fi: \(decision)"); return
        }
        // Only clear old Discovery consent after all provision evidence gates pass.
        // This prevents its own path-change reconnect from racing the UDP owner.
        discovery?.driver.cancel()
        guard let token=ownership.beginProvision(drained:discoveryDrained) else {
            provisionResult = .rejected(.busy); return
        }
        runtimeToken=token; runtimeTarget=target; pendingSSID=nil
        lastSent = -1; lastSendLog=0; provisionStarted=AppleDiscovery.now()
        record(.info,"ESP-Touch V1, Multicast, không nhập BSSID; bắt đầu mở UDP")
        let result=ProvisionEngine33.submit(ssid:ssid,password:password,active:foregrounded,busy:false,
            releaseAuthorized:releaseAuthorized,verifiedTarget:target,owner:hostOwner)
        provisionResult=result
        if result.accepted { pendingSSID=ssid; record(.info,"Bộ phát đã nhận yêu cầu, đang chờ gửi") }
        if !result.accepted {
            if case .host(let update)=result { completeProvision(update,owner:hostOwner,allowHandoff:false) }
            else { ownership.endProvision(token,terminal:.stopped,closed:!hostOwner.active); runtimeToken=nil; runtimeTarget=nil; record(.failure,"Bộ phát từ chối yêu cầu") }
        }
        publishOwnership()
    }
    private func completeProvision(_ update: HostUpdate, owner: HostRouteOwner46, allowHandoff: Bool) {
        guard let token=runtimeToken else { return }
        let elapsed=max(0,AppleDiscovery.now()-provisionStarted)
        if !owner.active || (update.sentCount != lastSent && (lastSent < 0 || elapsed-lastSendLog >= 1000)) {
            lastSent=update.sentCount; lastSendLog=elapsed
            record(.info,"UDP gói gửi được hệ thống chấp nhận: \(update.sentCount); \(elapsed) ms; RF chưa xác minh")
        }
        // A worker may reach terminal state between snapshot and UI polling.
        // Never consume a still-active snapshot as a terminal handoff.
        if update.status == .waiting || update.status == .sending { return }
        switch update.status {
        case .acknowledged: message="Đã nhận phản hồi; đang xác minh máy in."; record(.success,"Đã nhận ACK ESP-Touch; chưa xác nhận danh tính máy in")
        case .timeout: message="Hết thời gian cấp Wi-Fi. Xem nhật ký."; record(.failure,"Hết thời gian ESP-Touch, không nhận ACK")
        case .failed(let error):
            message="Không thể cấp Wi-Fi. Xem nhật ký."
            record(.failure,"ESP-Touch lỗi: \(error)")
            if case .os(_,let code)=error, LocalAccess46.permissionRelated(code) {
                message="Kiểm tra quyền Mạng cục bộ, sau đó nhấn kết nối lại."
                record(.failure,message)
            }
        case .cancelled: message="Đã hủy cấp Wi-Fi."; record(.info,"Đã hủy phiên ESP-Touch")
        default: record(.info,"Phiên ESP-Touch kết thúc: \(update.status)")
        }
        let terminal: RuntimeOwnership34.Terminal
        switch update.status {
        case .acknowledged: terminal = .acknowledged
        case .timeout where update.sentCount > 0: terminal = .sentWithoutAck
        case .failed(.close): terminal = .closeUncertain
        default: terminal = .stopped
        }
        if !allowHandoff { ownership.interruptProvision() }
        ownership.endProvision(token,terminal:terminal,closed:!owner.active && update.status != .failed(.close))
        let target=runtimeTarget
        runtimeToken=nil; runtimeTarget=nil
        // ACK is not printer identity. Handoff is only one TCP discovery on the
        // same independently reverified target and exact current Discovery record.
        if case .handoff(token)=ownership.phase {
            let selection: Record?
            if let target, verifiedTarget()==target, let discovery {
                let matches=Array(Set(discovery.records().filter {
                    $0.index == Int(target.index) && parse($0.ip)==target.address &&
                    parse($0.mask)==target.mask && $0.kind == .local && $0.bound
                }))
                selection=matches.count == 1 ? matches.first : nil
            } else { selection=nil }
            if ownership.takeHandoff(token,routeVerified:selection != nil,drained:discoveryDrained),
               let selection, let discovery {
                let ackIP=update.response.map { $0.source.reduce(UInt32(0)) { ($0 << 8) | UInt32($1) } }
                let candidate=ackIP.flatMap { ip in target?.peer(ip)==true ? format(ip) : nil }
                logDiscoveryScope(discovery.records(),selection:selection,target:candidate)
                let ok=discovery.driver.search(authorized:true,selection:selection,manualIP:candidate)
                if !ok { record(.failure,"Không khởi động được dò IP sau ESP-Touch") }
                if !ok { ownership.finishDiscovery(drained:discoveryDrained) }
                message=ok ? "Đang tìm máy in." : "Chưa thể tìm máy in. Hãy tìm lại."
            } else {
                message="Chưa xác minh được mạng để tìm máy in."; record(.failure,message)
            }
        }
        publishOwnership()
    }
    private func pollProvision() {
        guard runtimeToken != nil, let hostOwner else { return }
        let update=hostOwner.update
        provisionResult = .host(update)
        completeProvision(update,owner:hostOwner,allowHandoff:true)
    }
    func cancelExperiment() {
        startupResumeUntil=nil
        explicitIP=nil
        autoPrintIntent.cancel()
        pendingSSID=nil
        cancelDiagnostic()
        ownership.interruptProvision()
        if runtimeToken != nil, let hostOwner {
            let update=hostOwner.cancel()
            provisionResult = .host(update)
            completeProvision(update,owner:hostOwner,allowHandoff:false)
        }
        publishOwnership()
    }
    // Called only from the existing active-scene timer. One startup window,
    // no full scan, no print or automatic identity claim.
    func resumeSavedIfEligible() {
        guard let until=startupResumeUntil else { return }
        guard foregrounded, AppleDiscovery.now()<until, !operationsBlocked else {
            startupResumeUntil=nil; return
        }
        guard let discovery, trial==nil else { return }
        ownership.finishDiscovery(drained:discoveryDrained)
        guard ownership.idle, discovery.driver.canResumeSavedCandidate,
              ownership.beginDiscovery(drained:discoveryDrained) else { return }
        startupResumeUntil=nil
        record(.info,"Kiểm tra lại IP đã lưu; không phát ESP-Touch")
        let ok=discovery.driver.resumeSavedCandidate()
        if !ok { ownership.finishDiscovery(drained:discoveryDrained) }
        message=ok ? "Đang tìm lại IP máy in đã lưu." : "Chưa thể tìm lại IP máy in. Hãy tìm máy in."
        refresh()
    }
    func refresh() {
        pollProvision()
        pollDiagnostic()
        ownership.finishDiscovery(drained:discoveryDrained)
        publishOwnership()
        guard let discovery else { syncLog(); return }
        let d=discovery.driver
        if discovery.closureUncertain && !operationsBlocked { operationsBlocked=true; record(.failure,"TCP chưa xác nhận đóng; tạm khóa thao tác") }
        discoveryBusy=d.hasDiscoveryWork
        records=discovery.records().sorted { ($0.index,$0.ip,$0.mask) < ($1.index,$1.ip,$1.mask) }
        machine=d.machine; readyIP=d.handoff().map(format); storageError=d.storageError
        if machine.epoch != lastScanEpoch || machine.state != lastScanState {
            lastScanEpoch=machine.epoch; lastScanState=machine.state; lastExamined = -1
            switch machine.state {
            case .checkingPermission: record(.info,"Đang kiểm tra mạng cục bộ; chưa xác định quyền")
            case .searching: record(.info,"Đang dò TCP 9100")
            case .candidates:
                record(.success,"Tìm thấy \(machine.candidates.count) IP ứng viên; cần xác nhận máy in")
                if machine.epoch != lastCandidateEpoch {
                    lastCandidateEpoch=machine.epoch
                    ipDraft=ConnectionPolicy44.candidateDraft(machine.candidates).map(format) ?? ""
                }
                message=machine.candidates.count > 1 ? "Tìm thấy nhiều IP. Chọn đúng máy in rồi kết nối." : "Đã tìm thấy IP. Kiểm tra đúng máy in trước khi in thử."
            case .ready: record(.success,"Máy in đã được xác nhận")
            case .permissionRequired: record(.failure,"TCP bị từ chối; kiểm tra quyền Mạng cục bộ")
            case .permissionUnknown: record(.failure,"Chưa xác định được quyền hoặc đường truyền")
            case .routeUnverified: record(.failure,"Không xác minh được đường truyền TCP")
            case .noCandidate: record(.failure,"Không tìm thấy IP mở cổng máy in")
            case .incomplete: record(.failure,"Hết thời gian dò IP")
            case .resolving: record(.info,"Mạng thay đổi, cần xác minh lại")
            case .cancelled: record(.info,"Đã kết thúc hoặc hủy dò IP")
            default: break
            }
        }
        if machine.total>0 && machine.examined != lastExamined && (machine.state == .searching || machine.state == .checkingPermission) {
            lastExamined=machine.examined
            record(.info,"Tiến độ dò: \(machine.examined)/\(machine.total) IP")
        }
        // The explicit tap is consumed once, only after the same generation has
        // one candidate and the existing transport/ownership closure barrier drains.
        if let ip=autoPrintIntent.consume(epoch:machine.epoch,state:machine.state,candidates:machine.candidates,
            drained:discoveryDrained && ownership.idle,foreground:foregrounded && !operationsBlocked) {
            record(.info,"Kết nối TCP hợp lệ; tự động in một tờ xác nhận.")
            testPrint(ip)
        }
        syncLog()
    }
    private func logDiscoveryScope(_ rows:[Record],selection:Record?,target:String?) {
        if case .success(let context)=resolve(rows,selection:selection) {
            if let target { record(.info,"Kiểm tra IP \(target), TCP 9100") }
            else { record(.info,"Dò mạng \(format(context.network))–\(format(context.broadcast)), \(context.peers.count) IP") }
        }
    }
    func reconnect() {
        guard let target=ConnectionPolicy44.reconnectTarget(draft:ipDraft,saved:savedIP) else {
            message="Chưa có IP. Hãy nhấn Tìm máy in trong mạng Wi-Fi."; record(.failure,message); return
        }
        guard let ip=parse(target) else { explicitIP=nil; message="Địa chỉ IP không hợp lệ."; record(.failure,message); return }
        let authorized=explicitIP==ip
        explicitIP=nil // One owner selection, one explicit reconnect attempt.
        search(selection:nil,manualIP:target,authorizePrint:authorized)
    }
    func searchNetwork() {
        guard let diagnostic else { search(selection:nil); return }
        startupResumeUntil=nil; explicitIP=nil; autoPrintIntent.cancel()
        ownership.finishDiscovery(drained:discoveryDrained)
        guard !operationsBlocked, trial==nil, let discovery, !discovery.closureUncertain,
              ownership.idle, discoveryDrained, !diagnosticPending else { return }
        guard let scope=DiagnosticScope65.select(DarwinHostInventory.read(),discovery.records()) else {
            message="UDP: chưa xác minh được mạng cục bộ."; record(.failure,message); return
        }
        discovery.driver.cancel() // revoke old TCP consent before taking UDP owner
        pendingSSID=nil; provisionResult=nil
        logRoute(scope.route)
        record(.info,"Chẩn đoán UDP 9000; không cấp Wi-Fi, không in.")
        diagnosticPending=true
        _=diagnostic.start(approved:true,drained:discoveryDrained,scope:scope,now:AppleDiscovery.now(),owner:&ownership)
        finishDiagnosticIfNeeded()
        publishOwnership(); refresh()
    }
    private func pollDiagnostic() {
        guard diagnosticPending, let diagnostic, let discovery else { return }
        if discovery.closureUncertain { diagnostic.cancel(owner:&ownership) }
        else { diagnostic.poll(scope:DiagnosticScope65.select(DarwinHostInventory.read(),discovery.records()),now:AppleDiscovery.now(),owner:&ownership) }
        finishDiagnosticIfNeeded()
    }
    func cancelDiagnostic() {
        guard diagnosticPending, let diagnostic else { return }
        diagnostic.cancel(owner:&ownership); finishDiagnosticIfNeeded(); publishOwnership()
    }
    private func finishDiagnosticIfNeeded() {
        guard diagnosticPending, let diagnostic, diagnostic.status != .waiting else { return }
        diagnosticPending=false
        if diagnostic.status == .complete {
            message="UDP: \(diagnostic.replies.count) phản hồi; chưa xác minh máy in."
            record(.info,message)
            for reply in diagnostic.replies {
                let mac=reply.mac.map { String(format:"%02X",Int($0)) }.joined(separator:":")
                record(.info,"UDP ứng viên IP \(format(reply.ip)); MAC \(mac); chưa xác minh")
            }
        } else {
            message="UDP chẩn đoán kết thúc: \(diagnostic.status)."; record(.failure,message)
        }
        // Never prefill, persist, enroll or start a TCP/print from observations.
    }
    private func search(selection: Record?, manualIP: String? = nil, authorizePrint: Bool = false) {
        startupResumeUntil=nil
        explicitIP=nil
        ownership.finishDiscovery(drained:discoveryDrained)
        guard !operationsBlocked, trial==nil, let discovery, ownership.beginDiscovery(drained:discoveryDrained) else {
            record(.failure,"Không thể bắt đầu kết nối lại: đang bận hoặc chưa sẵn sàng"); return
        }
        autoPrintIntent.cancel()
        pendingSSID=nil; provisionResult=nil
        record(.info,manualIP == nil ? "Tìm máy in trong mạng Wi-Fi; không phát ESP-Touch" : "Kết nối lại bằng IP; không phát ESP-Touch")
        let rows=discovery.records()
        let candidates=Array(Set(rows.filter{$0.kind == .local && $0.bound}))
        let selected=selection ?? (candidates.count==1 ? candidates.first : nil)
        if let route=verifiedTarget() { logRoute(route) }
        let r=resolve(rows,selection:selected)
        switch r {
        case .failure(let reason):
            message="Không xác định được mạng cục bộ phù hợp."
            record(.failure,"Dò IP: \(reason)")
            discovery.driver.cancel()
        case .success(let context):
            if let manualIP, !context.allows(manualIP) {
                message="IP không thuộc mạng cục bộ hiện tại."; record(.failure,message); discovery.driver.cancel()
            } else {
                logDiscoveryScope(rows,selection:selected,target:manualIP)
                let ok=discovery.driver.search(authorized:true,selection:selected,manualIP:manualIP,interactive:true)
                if ok && authorizePrint && manualIP != nil { autoPrintIntent.arm(discovery.driver.machine.epoch) }
                message=ok ? "Đang kết nối máy in..." : "Không bắt đầu được kết nối."
                if !ok { record(.failure,message) }
            }
        }
        refresh()
    }
    func cancel() { startupResumeUntil=nil; explicitIP=nil; autoPrintIntent.cancel(); cancelDiagnostic(); guard !experimentBusy, !operationsBlocked, trial==nil else { return }; discovery?.driver.cancel(); refresh() }
    func testPrint(_ ip: UInt32) {
        startupResumeUntil=nil
        ownership.finishDiscovery(drained:discoveryDrained)
        guard foregrounded, !operationsBlocked, trial==nil, let discovery, !discovery.closureUncertain, ownership.beginPrint(drained:discoveryDrained) else { return }
        let epoch=discovery.driver.machine.epoch
        guard discovery.driver.beginTrial(epoch:epoch,ip:ip) else { ownership.rejectPrintBeforeOpen(); message="IP đã hết hạn hoặc đang dò. Hãy tìm lại."; refresh(); return }
        trial=Trial(epoch:epoch,ip:ip); printStage = .sending
        if let number=firstPrintSeries.begin(epoch:epoch,now:ProcessInfo.processInfo.systemUptime) {
            record(.info,"Lượt kiểm thử #\(number), epoch=\(epoch), mẫu Bill TEST-001.")
        }
        message="Đang gửi một lệnh in thử. Không tự gửi lại."; record(.info,message)
        let started=printer.printTest(ip:format(ip)) { [weak self] event in
            self?.printEvent(event)
        }
        if !started { firstPrintSeries.transport(.notStarted,trace:[]); finishUnconfirmedPrint("In thử chưa bắt đầu. Hãy tìm lại máy in.") }
        refresh()
    }
    private func printEvent(_ event: PrinterTCPClient.Event) {
        guard trial != nil else { return }
        switch event {
        case .uncertain:
            firstPrintSeries.transport(.uncertain,trace:printer.trace.entries)
            printStage = .quarantined; ownership.finishPrint(closed:false); publishOwnership()
            message="In thử: chưa xác nhận đóng kết nối. Thoát hẳn ứng dụng."; record(.failure,message)
        case .closed(let result):
            firstPrintSeries.transport(result == .sent ? .sent : .failed,trace:printer.trace.entries)
            if result == .sent && foregrounded && printStage == .sending {
                printStage = .awaitingPaper; message="Đã gửi lệnh và đóng kết nối. Chỉ xác nhận nếu đúng máy in đã in giấy."; record(.success,"Lệnh in đã gửi và TCP đã đóng; chờ xác nhận giấy")
            } else {
                finishUnconfirmedPrint("In thử chưa được xác nhận. Có thể tìm lại máy in; không tự gửi lại.")
            }
        }
        refresh()
    }
    func cancelPrintForLifecycle() {
        guard trial != nil, !operationsBlocked else { return }
        let awaitingPaper=sent
        printStage = .abandoned
        if awaitingPaper { finishUnconfirmedPrint("In thử đã hủy xác nhận. Hãy tìm lại máy in.") }
        else { printer.cancel() }
    }
    private func finishUnconfirmedPrint(_ notice:String) {
        guard let t=trial, let discovery else { return }
        _ = firstPrintSeries.paper(.unknown)
        discovery.driver.abortTrialAfterClose(epoch:t.epoch,ip:t.ip)
        trial=nil; printStage = .idle; pendingSSID=nil
        ownership.finishPrint(closed:true); publishOwnership()
        message=notice; record(.failure,notice); refresh()
    }
    func rejectPaper(partial: Bool = false) {
        guard sent, !operationsBlocked else { return }
        _ = firstPrintSeries.paper(partial ? .partial : .none)
        finishUnconfirmedPrint("In thử chưa có giấy xác nhận. Hãy tìm lại máy in.")
    }
    func confirmPaper() {
        guard let t=trial, sent, !operationsBlocked, foregrounded, let discovery else { return }
        _ = firstPrintSeries.paper(.complete)
        let ok=discovery.driver.finishTrial(epoch:t.epoch,ip:t.ip,sent:true,paper:true)
        if ok { ipDraft=format(t.ip); record(.success,"Đã xác nhận và lưu IP \(format(t.ip))") }
        else { record(.failure,"Chưa xác nhận hoặc không lưu được hồ sơ") }
        if ok, let ssid=pendingSSID { UserDefaults.standard.set(ssid,forKey:"XPLConfirmedSSID42") }
        pendingSSID=nil
        trial=nil; printStage = .idle
        ownership.finishPrint(closed:true); publishOwnership()
        message=ok ? "Đã xác nhận giấy và lưu IP. Sẵn sàng thao tác tiếp theo." : "Chưa xác nhận được máy in. Hãy tìm lại."
        refresh()
    }

}

@MainActor struct DiscoveryScreen: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model=LabScreenModel()
    @SwiftUI.State private var wifiSSID=UserDefaults.standard.string(forKey:"XPLConfirmedSSID42") ?? ""
    @SwiftUI.State private var experimentPassword=""
    @SwiftUI.State private var showPassword=false
    @SwiftUI.State private var pendingPrint: UInt32?
    @SwiftUI.State private var paperDialog=false
    @SwiftUI.State private var logsExpanded=true
    private let timer=Timer.publish(every:0.4,on:.main,in:.common).autoconnect()
    private let blue=Color(red:0,green:122.0/255,blue:1)
    private let green=Color(red:36.0/255,green:138.0/255,blue:61.0/255)
    private let card=Color(red:28.0/255,green:28.0/255,blue:30.0/255)
    private var busy: Bool { model.experimentBusy || model.discoveryBusy || model.trial != nil || model.operationsBlocked }
    private var canAct: Bool { !busy && scenePhase == .active }
    private var printIP: UInt32? {
        ConnectionPolicy44.printTarget(draft:parse(model.ipDraft),ready:model.readyIP.flatMap(parse),
            candidates:model.machine.state == .candidates ? model.machine.candidates : [])
    }
    private var status: String {
        if model.operationsBlocked { return "Không thể kết nối. Hãy mở lại ứng dụng." }
        if model.trial != nil { return model.sent ? "Vui lòng xác nhận giấy in." : "Đang in thử..." }
        if model.experimentBusy || model.discoveryBusy { return "Đang kết nối máy in..." }
        if model.readyIP != nil { return "Đã kết nối máy in" }
        if model.machine.state == .candidates { return model.machine.candidates.count > 1 ? "Chọn đúng IP rồi kết nối lại." : model.message }
        if model.machine.state == .permissionRequired { return "Kiểm tra quyền Mạng cục bộ trong Cài đặt." }
        if model.machine.state == .noCandidate || model.machine.state == .permissionUnknown ||
           model.machine.state == .routeUnverified || model.machine.state == .incomplete { return "Không thể kết nối máy in. Xem nhật ký." }
        return model.message
    }
    private func heading(_ text:String) -> some View {
        Text(text).font(.caption.weight(.semibold)).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading)
    }
    private func panel<Content:View>(@ViewBuilder _ content:()->Content) -> some View {
        VStack(alignment:.leading,spacing:12,content:content)
            .padding(16).frame(maxWidth:.infinity,alignment:.leading)
            .background(card,in:RoundedRectangle(cornerRadius:16))
    }
    private func action(_ title:String,icon:String,color:Color,enabled:Bool,run:@escaping ()->Void) -> some View {
        Button(action:run) {
            Label(title,systemImage:icon).font(.body.weight(.semibold))
                .multilineTextAlignment(.center).frame(maxWidth:.infinity).padding(.vertical,14).padding(.horizontal,8)
                .foregroundStyle(enabled ? Color.white : Color.gray)
                .background(enabled ? color : Color(white:0.16),in:RoundedRectangle(cornerRadius:12))
        }.buttonStyle(.plain).disabled(!enabled)
    }
    private func restoreCredentials() {
        if let saved=model.restoreCredentials() { wifiSSID=saved.ssid; experimentPassword=saved.password }
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    VStack(spacing:8) {
                        Image(systemName:"printer").font(.system(size:38)).foregroundStyle(.secondary)
                        Text(status).font(.subheadline).multilineTextAlignment(.center)
                        if model.experimentBusy || model.discoveryBusy { ProgressView() }
                    }.frame(maxWidth:.infinity).padding(.vertical,8)
                    heading("1. CẤP WI-FI CHO MÁY IN")
                    panel {
                        Text("Tên Wi-Fi (SSID)").font(.subheadline)
                        TextField("Nhập tên Wi-Fi",text:$wifiSSID).textFieldStyle(.roundedBorder)
                            .textInputAutocapitalization(.never).autocorrectionDisabled().disabled(busy)
                            .accessibilityIdentifier("wifiSSID")
                        Text("Mật khẩu Wi-Fi").font(.subheadline)
                        HStack {
                            Group {
                                if showPassword { TextField("Nhập mật khẩu",text:$experimentPassword) }
                                else { SecureField("Nhập mật khẩu",text:$experimentPassword) }
                            }.textFieldStyle(.roundedBorder).textInputAutocapitalization(.never)
                                .autocorrectionDisabled().accessibilityIdentifier("wifiPassword").disabled(busy)
                            Button { showPassword.toggle() } label: {
                                Image(systemName:showPassword ? "eye.slash" : "eye").foregroundStyle(blue)
                            }.buttonStyle(.plain).accessibilityLabel(showPassword ? "Ẩn mật khẩu" : "Hiện mật khẩu")
                        }
                        action("Cấp Wi-Fi và kết nối",icon:"wifi",color:blue,enabled:canAct) {
                            showPassword=false
                            model.submitProvision(ssid:wifiSSID,password:experimentPassword)
                        }.accessibilityIdentifier("provisionAction")
                    }
                    heading("2. KẾT NỐI MÁY IN ĐÃ CÓ WI-FI")
                    panel {
                        Text("Địa chỉ IP máy in").font(.subheadline)
                        TextField("Nhập IP hoặc sử dụng IP đã lưu",text:Binding(get:{model.ipDraft},set:{model.chooseIP($0)}))
                            .textFieldStyle(.roundedBorder).keyboardType(.numbersAndPunctuation)
                            .textInputAutocapitalization(.never).autocorrectionDisabled().disabled(busy)
                            .accessibilityIdentifier("printerIP")
                        action("Kết nối lại máy in",icon:"arrow.clockwise",color:blue,enabled:canAct) { model.reconnect() }
                            .accessibilityIdentifier("reconnectAction")
                        action("Tìm máy in trong mạng Wi-Fi",icon:"magnifyingglass",color:green,enabled:canAct) { model.searchNetwork() }
                            .accessibilityIdentifier("searchAction")
                        Text("Không nhớ IP? Nhấn tìm máy in để tự động dò lại.").font(.caption).foregroundStyle(.secondary)
                        if model.machine.state == .candidates && model.machine.candidates.count>1 {
                            Text("Chọn IP máy in").font(.subheadline)
                            ForEach(model.machine.candidates,id:\.self) { ip in
                                Button { model.chooseIP(format(ip)) } label: {
                                    Label(format(ip),systemImage:model.ipDraft==format(ip) ? "checkmark.circle.fill" : "circle")
                                }.disabled(busy)
                            }
                        }
                    }
                    panel {
                        Text("Kiểm thử các lượt in đầu phiên").font(.headline)
                        Text("Đánh dấu trước khi kết nối/in. Mỗi lượt in Bill TEST-001, tổng 30.000đ. Không tự in làm nóng.").font(.caption)
                        action("Đánh dấu đầu phiên",icon:"flag",color:blue,enabled:canAct) { model.markFirstPrintSeries() }
                        Text("Đã ghi \(model.firstPrintSeries.rows.count) lượt (giữ lượt đầu và 11 lượt gần nhất).").font(.caption)
                    }
                    action("In thử Bill mẫu",icon:"printer",color:blue,enabled:canAct && printIP != nil) { pendingPrint=printIP }
                    if model.trial != nil {
                        action("Xác nhận giấy in",icon:"checkmark",color:green,enabled:model.sent && scenePhase == .active) { paperDialog=true }
                    }
                    heading("3. NHẬT KÝ HOẠT ĐỘNG")
                    panel {
                        DisclosureGroup(isExpanded:$logsExpanded) {
                            VStack(alignment:.leading,spacing:8) {
                                if model.logEntries.isEmpty { Text("Chưa có nhật ký.").foregroundStyle(.secondary) }
                                ForEach(model.logEntries) { entry in
                                    VStack(alignment:.leading,spacing:2) {
                                        Text(ConnectionLog44.clock(entry.time)+" ["+entry.level.rawValue+"]")
                                            .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                                        Text(entry.message).font(.caption)
                                            .foregroundStyle(entry.level == .failure ? Color.red : (entry.level == .success ? Color.green : Color.primary))
                                    }.frame(maxWidth:.infinity,alignment:.leading)
                                }
                                ForEach(model.firstPrintSeries.logRows, id: \.self) { entry in
                                    Text(entry).font(.caption.monospaced()).frame(maxWidth:.infinity,alignment:.leading)
                                }
                            }.padding(.vertical,8)
                            Button { UIPasteboard.general.string=model.copiedLog() } label: {
                                Label("Sao chép log",systemImage:"doc.on.doc").frame(maxWidth:.infinity).padding(8)
                            }.buttonStyle(.bordered)
                        } label: { Label("Nhật ký kết nối",systemImage:"terminal").font(.headline) }
                    }
                }.padding(16)
            }.background(Color.black).navigationTitle("Xprinter Hotspot Lab").navigationBarTitleDisplayMode(.inline)
        }.preferredColorScheme(.dark)
        .onAppear { restoreCredentials(); if scenePhase == .active { model.foreground(true) }; model.refresh() }
        .onChange(of:scenePhase) { phase in
            if phase == .active { restoreCredentials(); model.foreground(true) }
            else { showPassword=false; model.cancelDiagnostic(); if phase == .background { model.foreground(false); pendingPrint=nil; paperDialog=false } }
        }
        .onDisappear { showPassword=false; model.cancelExperiment() }
        .onReceive(timer) { _ in if scenePhase == .active { model.resumeSavedIfEligible(); model.refresh() } }
        .alert("Gửi một lệnh in thử?",isPresented:Binding(get:{pendingPrint != nil},set:{if !$0 { pendingPrint=nil }})) {
            Button("In thử") { if let ip=pendingPrint,scenePhase == .active { model.testPrint(ip) }; pendingPrint=nil }
            Button("Hủy",role:.cancel) { pendingPrint=nil }
        } message: { Text("In Bill mẫu TEST-001, tổng 30.000đ, không có giá trị giao dịch.") }
        .alert("Xác nhận giấy đã in",isPresented:$paperDialog) {
            Button("In đầy đủ") { if scenePhase == .active { model.confirmPaper() } }
            Button("In thiếu") { if scenePhase == .active { model.rejectPaper(partial:true) } }
            Button("Không có giấy") { if scenePhase == .active { model.rejectPaper() } }
            Button("Hủy",role:.cancel) { }
        } message: { Text("Đủ hai món, tổng 30.000đ, dòng HET BILL MAU và cắt giấy.") }
    }
}
