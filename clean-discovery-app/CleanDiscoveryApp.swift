import SwiftUI
import Combine
import Foundation
import UIKit

@main @MainActor struct CleanDiscoveryApp: App {
    var body: some Scene { WindowGroup { DiscoveryScreen() } }
}

@MainActor final class LabScreenModel: ObservableObject {
    let printer = PrinterTCPClient() // identical print bytes; explicit closure callback
    private let discovery: AppleDiscovery?
    // Owner task 42 authorizes one explicit user-triggered live V2 candidate.
    private let hostOwner: HostRouteOwner? = HostRouteOwner(udp:DarwinHostUDP(),inventory:DarwinHostInventory.read)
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
    @Published private(set) var sent = false
    private var printAbandoned=false
    @Published private(set) var storageError = false
    struct Trial { let epoch: UInt64; let ip: UInt32 }
    init() {
        do {
            let root=try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
            let folder=root.appendingPathComponent("CleanDiscovery",isDirectory:true)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            discovery=AppleDiscovery(store:ProfileStore(url:folder.appendingPathComponent("printer-profile.json")))
        } catch { discovery=nil; message="Không mở được nơi lưu cấu hình. Không dò hoặc in thử."; storageError=true }
    }
    private var discoveryDrained: Bool { discovery?.driver.provisioningIdle ?? true }
    private var releaseAuthorized: Bool { true } // source authorization only; not a release
    private func verifiedTarget() -> HostRoute? { AutoHotspotRoute42.select(DarwinHostInventory.read()) }
    private func verifiedMode() -> VerifiedProvisionMode33? {
        // V2 zero-BSSID candidate; V1 requires real BSSID. Never fabricate V1 identity.
        VerifiedProvisionMode33(version:.v2,identity:.omittedV2Candidate)
    }

    private func publishOwnership() {
        experimentBusy=ownership.provisionBusy
        if ownership.phase == .quarantined {
            operationsBlocked=true
            discovery?.driver.suspendNewOperations()
        }
    }
    func foreground(_ value: Bool) {
        if value && !foregrounded {
            if discovery?.driver.machine.profile != nil { startupResumeUntil=AppleDiscovery.now()+5000 }
        }
        if !value { startupResumeUntil=nil }
        foregrounded=value
        ownership.setForeground(value)
        if !value { cancelExperiment(); cancelPrintForLifecycle() }
        hostOwner?.setForeground(value)
        discovery?.foreground(value); refresh()
    }
    func submitProvision(ssid: String, password: String) {
        startupResumeUntil=nil
        ownership.finishDiscovery(drained:discoveryDrained)
        guard !operationsBlocked else { return }
        guard ownership.idle, discoveryDrained, trial == nil else {
            if !ownership.provisionBusy { provisionResult = .rejected(.busy) }
            return
        }
        let target=verifiedTarget(), mode=verifiedMode()
        let decision=ProvisionDecision33.evaluate(ssid:ssid,password:password,active:foregrounded,busy:false,
            releaseAuthorized:releaseAuthorized,targetVerified:target?.valid == true,
            modeVerified:mode != nil,ownerAvailable:hostOwner != nil)
        guard decision == .ready, let target, let mode, let hostOwner else {
            provisionResult = .rejected(decision); return
        }
        // Only clear old Discovery consent after all provision evidence gates pass.
        // This prevents its own path-change reconnect from racing the UDP owner.
        discovery?.driver.cancel()
        guard let token=ownership.beginProvision(drained:discoveryDrained) else {
            provisionResult = .rejected(.busy); return
        }
        runtimeToken=token; runtimeTarget=target; pendingSSID=nil
        let result=ProvisionEngine33.submit(ssid:ssid,password:password,active:foregrounded,busy:false,
            releaseAuthorized:releaseAuthorized,verifiedTarget:target,mode:mode,owner:hostOwner)
        provisionResult=result
        if result.accepted { pendingSSID=ssid }
        if !result.accepted {
            if case .host(let update)=result { completeProvision(update,owner:hostOwner,allowHandoff:false) }
            else { ownership.endProvision(token,terminal:.stopped,closed:!hostOwner.active); runtimeToken=nil; runtimeTarget=nil }
        }
        publishOwnership()
    }
    private func completeProvision(_ update: HostUpdate, owner: HostRouteOwner, allowHandoff: Bool) {
        guard let token=runtimeToken else { return }
        if owner.active && (update.status == .waiting || update.status == .sending) { return }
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
                let ok=discovery.driver.search(authorized:true,selection:selection,manualIP:candidate)
                if !ok { ownership.finishDiscovery(drained:discoveryDrained) }
                message=ok ? "Đã nhận phản hồi. Đang tìm máy in." : "Chưa thể tìm máy in. Hãy tìm lại."
            } else {
                message="Đã nhận phản hồi nhưng chưa xác minh được mạng để tìm máy in."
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
        pendingSSID=nil
        ownership.interruptProvision()
        if runtimeToken != nil, let hostOwner {
            let update=hostOwner.cancel()
            provisionResult = .host(update)
            completeProvision(update,owner:hostOwner,allowHandoff:false)
        }
        publishOwnership()
    }
    func resetProvisionResult() {
        if !ownership.provisionBusy && !operationsBlocked { provisionResult=nil }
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
        let ok=discovery.driver.resumeSavedCandidate()
        if !ok { ownership.finishDiscovery(drained:discoveryDrained) }
        message=ok ? "Đang tìm lại IP máy in đã lưu." : "Chưa thể tìm lại IP máy in. Hãy tìm máy in."
        refresh()
    }
    func refresh() {
        pollProvision()
        ownership.finishDiscovery(drained:discoveryDrained)
        publishOwnership()
        guard let discovery else { return }
        let d=discovery.driver
        if discovery.closureUncertain { operationsBlocked=true }
        discoveryBusy=d.hasDiscoveryWork
        records=discovery.records().sorted { ($0.index,$0.ip,$0.mask) < ($1.index,$1.ip,$1.mask) }
        machine=d.machine; readyIP=d.handoff().map(format); storageError=d.storageError
    }
    func search(selection: Record?, manualIP: String? = nil) {
        startupResumeUntil=nil
        ownership.finishDiscovery(drained:discoveryDrained)
        guard trial==nil, let discovery, ownership.beginDiscovery(drained:discoveryDrained) else { return }
        let r=resolve(discovery.records(),selection:selection)
        switch r {
        case .failure(let reason): message="Chưa xác minh được mạng: \(reason). Kiểm tra Hotspot và chọn đúng mạng."; discovery.driver.cancel()
        case .success:
            let ok=discovery.driver.search(authorized:true,selection:selection,manualIP:manualIP)
            message=ok ? "Đang kiểm tra mạng đã chọn. Có thể iOS sẽ hỏi quyền Mạng cục bộ." : "Không bắt đầu được. Kiểm tra IP hoặc chờ kết nối trước đóng."
        }
        refresh()
    }
    func cancel() { startupResumeUntil=nil; guard !experimentBusy, !operationsBlocked, trial==nil else { return }; discovery?.driver.cancel(); refresh() }
    func testPrint(_ ip: UInt32) {
        startupResumeUntil=nil
        ownership.finishDiscovery(drained:discoveryDrained)
        guard trial==nil, let discovery, ownership.beginPrint(drained:discoveryDrained) else { return }
        let epoch=discovery.driver.machine.epoch
        guard discovery.driver.beginTrial(epoch:epoch,ip:ip) else { ownership.rejectPrintBeforeOpen(); message="IP đã hết hạn hoặc đang dò. Hãy tìm lại."; refresh(); return }
        trial=Trial(epoch:epoch,ip:ip); sent=false; printAbandoned=false
        message="Đang gửi một lệnh in thử. Không tự gửi lại."
        let started=printer.printTest(ip:format(ip)) { [weak self] event in
            self?.printEvent(event)
        }
        if !started { finishUnconfirmedPrint("In thử chưa bắt đầu. Hãy tìm lại máy in.") }
        refresh()
    }
    private func printEvent(_ event: PrinterTCPClient.Event) {
        guard trial != nil else { return }
        switch event {
        case .uncertain:
            sent=false; ownership.finishPrint(closed:false); publishOwnership()
            message="In thử: chưa xác nhận đóng kết nối. Thoát hẳn ứng dụng."
        case .closed(let result):
            if result == .sent && foregrounded && !printAbandoned {
                sent=true; message="Đã gửi lệnh và đóng kết nối. Chỉ xác nhận nếu đúng máy in đã in giấy."
            } else {
                finishUnconfirmedPrint("In thử chưa được xác nhận. Có thể tìm lại máy in; không tự gửi lại.")
            }
        }
        refresh()
    }
    func cancelPrintForLifecycle() {
        guard trial != nil, !operationsBlocked else { return }
        printAbandoned=true
        if sent { finishUnconfirmedPrint("In thử đã hủy xác nhận. Hãy tìm lại máy in.") }
        else { printer.cancel() }
    }
    private func finishUnconfirmedPrint(_ notice:String) {
        guard let t=trial, let discovery else { return }
        discovery.driver.abortTrialAfterClose(epoch:t.epoch,ip:t.ip)
        trial=nil; sent=false; printAbandoned=false; pendingSSID=nil
        ownership.finishPrint(closed:true); publishOwnership()
        message=notice; refresh()
    }
    func rejectPaper() {
        guard sent, !operationsBlocked else { return }
        finishUnconfirmedPrint("In thử chưa có giấy xác nhận. Hãy tìm lại máy in.")
    }
    func confirmPaper() {
        guard let t=trial, sent, !operationsBlocked, !printAbandoned, foregrounded, let discovery else { return }
        let ok=discovery.driver.finishTrial(epoch:t.epoch,ip:t.ip,sent:true,paper:true)
        if ok, let ssid=pendingSSID { UserDefaults.standard.set(ssid,forKey:"XPLConfirmedSSID42"); pendingSSID=nil }
        trial=nil; sent=false; printAbandoned=false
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
    private let timer=Timer.publish(every:0.4,on:.main,in:.common).autoconnect()
    private var busy: Bool { model.experimentBusy || model.discoveryBusy || model.trial != nil || model.operationsBlocked }
    private var canSubmit: Bool {
        ProvisionFormPolicy.canSubmit(ssid:wifiSSID,password:experimentPassword,active:scenePhase == .active,busy:busy)
    }
    private var printIP: UInt32? {
        if let ready=model.readyIP { return parse(ready) }
        if model.machine.state == .candidates && model.machine.candidates.count == 1 { return model.machine.candidates.first }
        return nil
    }
    private var status: String {
        if model.operationsBlocked { return "Không thể kết nối máy in. Hãy mở lại ứng dụng." }
        if model.trial != nil { return model.sent ? "Vui lòng xác nhận giấy in." : "Đang in thử..." }
        if model.experimentBusy || model.discoveryBusy { return "Đang kết nối máy in..." }
        if model.readyIP != nil { return "Đã kết nối máy in" }
        if model.machine.state == .candidates {
            return printIP != nil ? "Đã tìm thấy máy in. Hãy in thử để xác nhận." : "Tìm thấy nhiều thiết bị. Chỉ bật máy in cần kết nối rồi thử lại."
        }
        if model.machine.state == .permissionRequired { return "Cho phép Mạng cục bộ trong Cài đặt iPhone rồi thử lại." }
        if model.machine.state == .noCandidate || model.machine.state == .permissionUnknown ||
            model.machine.state == .routeUnverified || model.machine.state == .incomplete { return "Không thể kết nối máy in. Kiểm tra Hotspot và thử lại." }
        if let outcome=model.provisionResult, !outcome.accepted {
            return "Không thể kết nối máy in. Kiểm tra Hotspot và thử lại."
        }
        return "Chưa kết nối máy in"
    }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Tên Wi-Fi (SSID)").font(.subheadline)
                    TextField("Nhập tên Wi-Fi",text:$wifiSSID)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .accessibilityIdentifier("wifiSSID").disabled(busy)
                    Text("Mật khẩu Wi-Fi").font(.subheadline)
                    HStack {
                        Group {
                            if showPassword { TextField("Nhập mật khẩu",text:$experimentPassword) }
                            else { SecureField("Nhập mật khẩu",text:$experimentPassword) }
                        }.textInputAutocapitalization(.never).autocorrectionDisabled()
                        .accessibilityIdentifier("wifiPassword").disabled(busy)
                        Button { showPassword.toggle() } label: {
                            Image(systemName:showPassword ? "eye.slash" : "eye")
                        }.buttonStyle(.borderless)
                        .accessibilityLabel(showPassword ? "Ẩn mật khẩu" : "Hiện mật khẩu").disabled(busy)
                    }
                    Button("Kết nối máy in") {
                        model.submitProvision(ssid:wifiSSID,password:experimentPassword)
                        experimentPassword=""; showPassword=false
                    }.disabled(!canSubmit).accessibilityIdentifier("provisionAction")
                    Text(status).font(.footnote).foregroundStyle(.secondary)
                    if model.experimentBusy || model.discoveryBusy { ProgressView() }
                }
                Section {
                    Button("In thử") { pendingPrint=printIP }
                        .disabled(busy || scenePhase != .active || printIP==nil)
                    if model.trial != nil {
                        Button("Xác nhận giấy in") { paperDialog=true }.disabled(!model.sent || scenePhase != .active)
                    }
                }
            }.navigationTitle("Xprinter Hotspot Lab").navigationBarTitleDisplayMode(.inline)
        }
        .onAppear { if scenePhase == .active { model.foreground(true) }; model.refresh() }
        .onChange(of:scenePhase) { phase in
            if phase == .active { model.foreground(true) }
            else if phase == .background {
                experimentPassword=""; showPassword=false
                model.foreground(false); pendingPrint=nil; paperDialog=false
            }
        }
        .onDisappear { experimentPassword=""; showPassword=false; model.cancelExperiment() }
        .onReceive(timer) { _ in if scenePhase == .active { model.resumeSavedIfEligible(); model.refresh() } }
        .alert("Gửi một lệnh in thử?",isPresented:Binding(get:{pendingPrint != nil},set:{if !$0 { pendingPrint=nil }})) {
            Button("In thử") { if let ip=pendingPrint,scenePhase == .active { model.testPrint(ip) }; pendingPrint=nil }
            Button("Hủy",role:.cancel) { pendingPrint=nil }
        } message: { Text("Chỉ in trên máy in của anh.") }
        .alert("Xác nhận giấy đã in",isPresented:$paperDialog) {
            Button("Xác nhận") { if scenePhase == .active { model.confirmPaper() } }
            Button("Chưa in",role:.cancel) { model.rejectPaper() }
        } message: { Text("Xác nhận nếu đúng máy in đã thực sự in tờ giấy thử.") }
    }
}
