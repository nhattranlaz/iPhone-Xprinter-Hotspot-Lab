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
    // No native UDP adapter is instantiated in task 34. All three evidence gates
    // remain deliberately unavailable until a separately approved device task.
    private let hostOwner: HostRouteOwner? = nil
    private var ownership=RuntimeOwnership34()
    private var runtimeToken: UInt64?
    private var runtimeTarget: HostRoute?
    private var foregrounded = false
    private var startupResumeArmed=false
    private var startupResumeUntil: Int?
    @Published private(set) var experimentBusy = false
    @Published private(set) var discoveryBusy = false
    @Published private(set) var operationsBlocked = false
    @Published private(set) var provisionResult: ProvisionResult33?
    @Published private(set) var machine = Machine(profile:nil)
    @Published private(set) var records: [Record] = []
    @Published private(set) var readyIP: String?
    @Published private(set) var message = "Bật Điểm truy cập cá nhân, kết nối máy in vào mạng đó rồi tìm."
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
    private var releaseAuthorized: Bool { false }
    private func verifiedTarget() -> HostRoute? { nil }
    private func verifiedMode() -> VerifiedProvisionMode33? { nil }

    private func publishOwnership() {
        experimentBusy=ownership.provisionBusy
        if ownership.phase == .quarantined {
            operationsBlocked=true
            discovery?.driver.suspendNewOperations()
        }
    }
    func foreground(_ value: Bool) {
        if value && !startupResumeArmed {
            startupResumeArmed=true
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
        runtimeToken=token; runtimeTarget=target
        let result=ProvisionEngine33.submit(ssid:ssid,password:password,active:foregrounded,busy:false,
            releaseAuthorized:releaseAuthorized,verifiedTarget:target,mode:mode,owner:hostOwner)
        provisionResult=result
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
                let ok=discovery.driver.search(authorized:true,selection:selection)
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
        trial=nil; sent=false; printAbandoned=false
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
        trial=nil; sent=false; printAbandoned=false
        ownership.finishPrint(closed:true); publishOwnership()
        message=ok ? "Đã xác nhận giấy và lưu IP. Sẵn sàng thao tác tiếp theo." : "Chưa xác nhận được máy in. Hãy tìm lại."
        refresh()
    }

}

@MainActor struct DiscoveryScreen: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @StateObject private var model=LabScreenModel()
    @SwiftUI.State private var selected: Record?
    @SwiftUI.State private var manualIP=""
    @SwiftUI.State private var wifiSSID=""
    @SwiftUI.State private var showPassword=false
    @SwiftUI.State private var experimentPassword=""
    @SwiftUI.State private var pendingPrint: UInt32?
    @SwiftUI.State private var paperDialog=false
    private let timer=Timer.publish(every:0.4,on:.main,in:.common).autoconnect()
    private var scanning: Bool { model.experimentBusy || model.discoveryBusy }
    private var eligible:[Record] { Array(Set(model.records.filter{$0.kind == .local && $0.bound})).sorted { ($0.index,$0.ip,$0.mask) < ($1.index,$1.ip,$1.mask) } }
    private var busy: Bool { scanning || model.trial != nil || model.operationsBlocked }
    private var canSubmit: Bool {
        ProvisionFormPolicy.canSubmit(ssid:wifiSSID,password:experimentPassword,active:scenePhase == .active,busy:busy)
    }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing:8) {
                        Image(systemName:"printer").font(.system(size:40)).foregroundStyle(.secondary)
                        Label(model.readyIP == nil ? "Chưa kết nối máy in" : "Đã xác nhận máy in",systemImage:model.readyIP == nil ? "circle" : "checkmark.circle.fill")
                        if let ready=model.readyIP { Text(ready).font(.caption).foregroundStyle(.secondary) }
                    }.frame(maxWidth:.infinity).padding(.vertical,8)
                }
                Section("1. Cấp Wi-Fi cho máy in") {
                    Text("Tên Wi-Fi (SSID)").font(.subheadline)
                    TextField("Nhập tên Wi-Fi",text:$wifiSSID)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .accessibilityIdentifier("wifiSSID")
                    Text("Mật khẩu Wi-Fi").font(.subheadline)
                    HStack {
                        Group {
                            if showPassword { TextField("Nhập mật khẩu",text:$experimentPassword) }
                            else { SecureField("Nhập mật khẩu",text:$experimentPassword) }
                        }.textInputAutocapitalization(.never).autocorrectionDisabled()
                        .keyboardType(.default).accessibilityIdentifier("wifiPassword")
                        Button { showPassword.toggle() } label: {
                            Image(systemName:showPassword ? "eye.slash" : "eye")
                        }.buttonStyle(.borderless)
                        .accessibilityLabel(showPassword ? "Ẩn mật khẩu" : "Hiện mật khẩu")
                    }
                    Button("Cấp Wi-Fi và kết nối") {
                        model.submitProvision(ssid:wifiSSID,password:experimentPassword)
                        showPassword=false
                    }.disabled(!canSubmit).accessibilityIdentifier("provisionAction")
                    Text(model.provisionResult?.message ?? "Chức năng cấp Wi-Fi chưa được mở.")
                        .font(.footnote).foregroundStyle(.secondary)
                    if !experimentPassword.isEmpty {
                        Button("Xóa mật khẩu",role:.cancel) { clearPassword() }
                    }
                    if model.experimentBusy {
                        Button("Hủy cấp Wi-Fi",role:.cancel) { clearPassword(); model.cancelExperiment() }
                    }
                }
                Section("2. Tìm máy in trong mạng") {
                    Text("Dành cho máy in đã kết nối Wi-Fi.").font(.footnote).foregroundStyle(.secondary)
                    Button("Tìm máy in") { model.search(selection:selected) }
                        .disabled(busy || scenePhase != .active).accessibilityIdentifier("searchAction")
                    if scanning && !model.experimentBusy && model.trial == nil {
                        Button("Hủy tìm kiếm",role:.cancel) { model.cancel() }
                    }
                    if model.machine.state == .searching && model.machine.total>0 {
                        ProgressView(value:Double(model.machine.examined),total:Double(model.machine.total))
                    }
                }
                Section {
                    Text(friendlyStatus).font(.subheadline)
                    if model.storageError { Text("Không lưu được cấu hình.").foregroundStyle(.red).font(.footnote) }
                    if model.machine.state == .candidates {
                        ForEach(model.machine.candidates,id:\.self) { ip in
                            Button(model.machine.candidates.count == 1 ? "In thử" : "In thử tại \(format(ip))") { pendingPrint=ip }
                                .disabled(busy || scenePhase != .active)
                        }
                    } else if model.trial == nil {
                        Button("In thử") {
                            if let ready=model.readyIP, let ip=parse(ready) { pendingPrint=ip }
                        }.disabled(busy || scenePhase != .active || model.readyIP == nil)
                    }
                    if let t=model.trial {
                        Text("IP đang in thử: \(format(t.ip))")
                        Text(model.message).font(.footnote)
                        Button("Đã thấy giấy in đúng máy") { paperDialog=true }.disabled(!model.sent || scenePhase != .active)
                    }
                }
                Section {
                    NavigationLink {
                        advancedSettings
                    } label: {
                        Label("Cài đặt nâng cao",systemImage:"gearshape")
                    }
                }
            }.navigationTitle("Xprinter Hotspot Lab").navigationBarTitleDisplayMode(.inline)
        }
        .onAppear { if scenePhase == .active { model.foreground(true) }; model.refresh() }
        .onChange(of:wifiSSID) { _ in model.resetProvisionResult() }
        .onChange(of:experimentPassword) { _ in model.resetProvisionResult() }
        .onChange(of:scenePhase) { phase in
            if phase == .active { model.foreground(true) }
            else {
                clearPassword(); model.cancelExperiment(); model.cancelPrintForLifecycle()
                if phase == .background { model.foreground(false); pendingPrint=nil; paperDialog=false }
            }
            // Discovery may keep waiting during a permission prompt; ESP-Touch is
            // intentionally cancelled on inactive, and requires a fresh explicit tap.
        }
        .onDisappear { clearPassword(); model.cancelExperiment() }
        .onReceive(timer) { _ in if scenePhase == .active { model.resumeSavedIfEligible(); model.refresh(); if let selected,!eligible.contains(selected) { self.selected=nil } } }
        .alert("Gửi một lệnh in thử?",isPresented:Binding(get:{pendingPrint != nil},set:{if !$0 { pendingPrint=nil }})) {
            Button("In thử") { if let ip=pendingPrint,scenePhase == .active { model.testPrint(ip) }; pendingPrint=nil }
            Button("Hủy",role:.cancel) { pendingPrint=nil }
        } message: { Text("Chỉ dùng với máy in của anh. IP mở cổng 9100 chưa chứng minh danh tính.") }
        .alert("Xác nhận giấy đã in",isPresented:$paperDialog) {
            Button("Xác nhận") { if scenePhase == .active { model.confirmPaper() } }
            Button("Chưa in",role:.cancel) { model.rejectPaper() }
        } message: { Text("Xác nhận nếu đúng máy in đã thực sự in tờ giấy thử.") }
    }
    private func clearPassword() {
        experimentPassword=""; showPassword=false; model.resetProvisionResult()
    }
    private var advancedSettings: some View {
        Form {
            Section("Mạng máy in") {
                Picker("Mạng cần dò",selection:$selected) {
                    Text("Tự chọn nếu duy nhất").tag(nil as Record?)
                    ForEach(eligible,id:\.self) { (record: Record) in
                        let optionTitle = "\(record.ip) · \(record.mask)"
                        Text(optionTitle).tag(Optional<Record>.some(record))
                    }
                }.disabled(busy)
                if eligible.isEmpty { Text("Chưa có interface cục bộ được xác minh.").foregroundStyle(.secondary) }
                TextField("IP máy in (thủ công)",text:$manualIP)
                    .keyboardType(.numbersAndPunctuation).autocorrectionDisabled().disabled(busy)
                Button("Kiểm tra IP này") { model.search(selection:selected,manualIP:manualIP) }
                    .disabled(busy || manualIP.isEmpty || scenePhase != .active)
                if scanning && !model.experimentBusy && model.trial == nil {
                    Button("Hủy tìm kiếm",role:.cancel) { model.cancel() }
                }
                if let host=model.machine.profile?.host { Text("IP đã lưu (chỉ gợi ý): \(format(host))") }
                Button("Cài đặt quyền Mạng cục bộ") { if let url=URL(string:UIApplication.openSettingsURLString) { openURL(url) } }
            }
            Section("Chẩn đoán") {
                DisclosureGroup("Chẩn đoán interface") {
                    ForEach(Array(Set(model.records)),id:\.self) { r in
                        Text("#\(r.index) · \(r.ip) · \(r.mask) · \(r.kind.rawValue) · \(r.bound ? "có đường ràng buộc" : "chưa ràng buộc")").font(.caption)
                    }
                }
                NativeRouteDiagnosticView()
                Text(model.message).font(.footnote)
                Text(statusText).font(.footnote)
                if model.machine.total>0 { Text("\(model.machine.examined)/\(model.machine.total) IP") }
            }
        }.navigationTitle("Cài đặt nâng cao").navigationBarTitleDisplayMode(.inline)
    }
    private var friendlyStatus:String {
        if model.operationsBlocked { return "Chưa xác nhận đóng kết nối. Thoát hẳn ứng dụng trước thao tác tiếp theo." }
        if model.trial == nil && !scanning && [.idle,.cancelled,.candidates,.ready].contains(model.machine.state) && (model.machine.state != .ready || model.readyIP != nil) && (model.message.hasPrefix("In thử") || model.message.hasPrefix("Đã xác nhận giấy") || model.message.hasPrefix("Chưa xác nhận được máy in")) { return model.message }
        if model.message.hasPrefix("Chưa xác minh được mạng:") && model.machine.state != .ready {
            return "Chưa xác minh được mạng. Kiểm tra Hotspot và Cài đặt nâng cao."
        }
        switch model.machine.state {
        case .idle,.cancelled: return "Sẵn sàng kết nối"
        case .resolving: return "Đang kiểm tra lại mạng"
        case .deferred: return "Đang bận, chưa dò"
        case .checkingPermission: return "Đang kiểm tra quyền Mạng cục bộ"
        case .searching: return "Đang tìm máy in"
        case .candidates: return "Đã tìm thấy IP ứng viên. Cần in thử để xác nhận máy."
        case .ready: return model.readyIP==nil ? "Cần tìm và xác nhận lại máy in" : "Đã xác nhận máy in"
        case .permissionRequired: return "Cần quyền Mạng cục bộ; kiểm tra Cài đặt"
        case .permissionUnknown: return "Chưa xác định quyền hoặc mạng"
        case .routeUnverified: return "Chưa xác minh được mạng"
        case .noCandidate: return "Chưa tìm thấy máy in"
        case .incomplete: return "Hết thời gian tìm kiếm"
        }
    }
    private var statusText:String {
        switch model.machine.state {
        case .idle,.cancelled: return "Chưa dò / đã hủy"
        case .resolving: return "Đang kiểm tra lại mạng"
        case .deferred: return "Đang bận, chưa dò"
        case .checkingPermission: return "Đang kiểm tra quyền và đường truyền"
        case .searching: return "Đang dò TCP 9100"
        case .candidates: return "Có IP ứng viên; cần xác nhận giấy"
        case .ready: return model.readyIP==nil ? "Xác nhận đã hết hạn; cần dò lại" : "Đã xác nhận máy in"
        case .permissionRequired: return "Cần quyền Mạng cục bộ; kiểm tra Cài đặt"
        case .permissionUnknown: return "Chưa xác định quyền/đường truyền; thử lại khi mạng sẵn sàng"
        case .routeUnverified: return "Chưa xác minh được interface/đường truyền"
        case .noCandidate: return "Chưa tìm thấy IP mở cổng 9100 trong phạm vi đã kiểm tra"
        case .incomplete: return "Hết thời gian; lượt dò chưa hoàn tất"
        }
    }
}
