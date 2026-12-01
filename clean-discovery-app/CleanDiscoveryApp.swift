import SwiftUI
import Combine
import Foundation
import UIKit

@main @MainActor struct CleanDiscoveryApp: App {
    var body: some Scene { WindowGroup { DiscoveryScreen() } }
}

@MainActor final class LabScreenModel: ObservableObject {
    let printer = PrinterTCPClient() // frozen original source, explicit test only
    private let discovery: AppleDiscovery?
    private let experiment = PasswordExperimentSession(channel: TouchNativeChannel())
    private var experimentTask: Task<Void,Never>?
    private var foregrounded = false
    @Published private(set) var experimentBusy = false
    // Runtime cannot independently attest distribution signing or the Local Network
    // grant. The approved packaging path must verify the exact IPA before release.
    // UNKNOWN remains UNKNOWN; only this explicit lab mode permits an OS-gated attempt.
    private let experimentSigning: PreflightEvidence = .unknown
    private var experimentPermission: PreflightEvidence {
        discovery?.driver.state == .permissionRequired ? .denied : .unknown
    }
    var experimentAvailable: Bool { ExperimentRelease.enabled && ExperimentRelease.packageSelected }
    var experimentCanStart: Bool { experimentAvailable && foregrounded && !experimentBusy && trial == nil && discovery?.driver.firstJoinEligible == true && experimentPermission != .denied }
    @Published private(set) var machine = Machine(profile:nil)
    @Published private(set) var records: [Record] = []
    @Published private(set) var readyIP: String?
    @Published private(set) var message = "Bật Điểm truy cập cá nhân, kết nối máy in vào mạng đó rồi tìm."
    @Published private(set) var trial: Trial?
    @Published private(set) var sent = false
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
    func foreground(_ value: Bool) {
        foregrounded = value
        if !value { cancelExperiment() }
        discovery?.foreground(value); refresh()
    }
    private func experimentGate() -> ExperimentGate {
        // A start tap explicitly confirms owned Hotspot and consents to this one setup.
        ExperimentGate(released: ExperimentRelease.enabled, foreground: foregrounded,
                       consent: true, hostConfirmed: true, signed: experimentSigning, permission: experimentPermission,
                       osControlledFirstJoin: true, approvedPackagePath: ExperimentRelease.packageSelected)
    }
    private func routeForExperiment(_ selection: Record?, gate: ExperimentGate) -> (TouchHost, Row)? {
        // Before the first station joins, NWPath may not expose a usable TCP route.
        // The native inventory still must identify one eligible local broadcast row.
        guard case .available(let inventory) = nativeSnapshot() else { return nil }
        return firstJoinHost(gate: gate, inventory: inventory, selection: selection)
    }
    func startExperiment(password: String, selection: Record?) {
        guard experimentCanStart, let d = discovery else {
            message = "Cấp Wi-Fi thử nghiệm đang khóa, mạng bị từ chối hoặc đang bận. Không gửi dữ liệu."; return
        }
        let gate = experimentGate()
        guard let (host, row) = routeForExperiment(selection, gate: gate),
              (try? PasswordExperiment.prepare(password: password, host: host)) != nil else {
            message = "Mật khẩu phải có 8–63 ký tự ASCII hoặc đường truyền chưa xác minh."; return
        }
        guard nativeFirstJoinPreflight(gate: gate, selected: row) == .boundOnly else {
            message = "Chưa xác minh được UDP. Không gửi cấu hình."; return
        }
        d.driver.cancel() // remove prior Discovery consent/reconnect before UDP opens
        guard let (currentHost, currentRow) = routeForExperiment(selection, gate: gate),
              currentHost == host, currentRow == row,
              experiment.start(password: password, host: host,
                               gate: gate, discoveryIdle: d.driver.provisioningIdle, now: AppleDiscovery.now()) else {
            experimentBusy = experiment.blocksDiscovery
            message = "Không mở được phiên thử nghiệm. Không tự thử lại."; refresh(); return
        }
        experimentBusy = true
        message = "Đang thử cấp Wi-Fi V2 theo quyền iOS. Chưa xác nhận máy in kết nối."
        experimentTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if !self.stepExperiment(selection: selection) { return }
                try? await Task.sleep(nanoseconds: 15_000_000)
            }
        }
        refresh()
    }
    private func stepExperiment(selection: Record?) -> Bool {
        guard let d = discovery else { cancelExperiment(); return false }
        let gate = experimentGate()
        let result = experiment.tick(now: AppleDiscovery.now(), host: routeForExperiment(selection, gate: gate)?.0,
                                     gate: gate, discoveryIdle: d.driver.provisioningIdle, handoff: { host in
            let records = d.records()
            guard touchDiscovery(host, records: records, transportClosed: true, authorized: gate.allowed) != nil,
                  let exact = records.first(where: { $0.index == Int(host.index) && parse($0.ip) == host.ip && parse($0.mask) == host.mask && $0.kind == .local && $0.bound }),
                  d.driver.provisioningIdle else { return false }
            return d.driver.search(authorized: true, selection: exact)
        })
        experimentBusy = experiment.blocksDiscovery
        switch result {
        case .waiting, .sent: return true
        case .readyForDiscovery: message = "Đã đóng UDP. Đang dò IP; chưa xác nhận máy in."
        case .stopped: message = "Đã dừng thử nghiệm. Cần dò lại."
        case .transportFailed: message = "iOS hoặc đường truyền từ chối UDP, hoặc lỗi đóng socket. Kiểm tra quyền Mạng cục bộ; nếu chưa đóng được, thoát hẳn app. Không tự gửi lại."
        }
        experimentTask = nil; refresh(); return false
    }
    func cancelExperiment() {
        experimentTask?.cancel(); experimentTask = nil
        if experiment.active {
            let result = experiment.cancel()
            message = result == .transportFailed ? "Không xác nhận được đóng UDP. Thoát hẳn app." : "Đã hủy cấp Wi-Fi thử nghiệm."
        }
        experimentBusy = experiment.blocksDiscovery
    }
    func refresh() {
        guard let discovery else { return }
        let d=discovery.driver
        records=discovery.records().sorted { ($0.index,$0.ip,$0.mask) < ($1.index,$1.ip,$1.mask) }
        machine=d.machine; readyIP=d.handoff().map(format); storageError=d.storageError
    }
    func search(selection: Record?, manualIP: String? = nil) {
        guard !experimentBusy, trial==nil, let discovery else { return }
        let r=resolve(discovery.records(),selection:selection)
        switch r {
        case .failure(let reason): message="Chưa xác minh được mạng: \(reason). Kiểm tra Hotspot và chọn đúng mạng."; discovery.driver.cancel()
        case .success:
            let ok=discovery.driver.search(authorized:true,selection:selection,manualIP:manualIP)
            message=ok ? "Đang kiểm tra mạng đã chọn. Có thể iOS sẽ hỏi quyền Mạng cục bộ." : "Không bắt đầu được. Kiểm tra IP hoặc chờ kết nối trước đóng."
        }
        refresh()
    }
    func cancel() { guard !experimentBusy, trial==nil else { return }; discovery?.driver.cancel(); refresh() }
    func testPrint(_ ip: UInt32) {
        guard !experimentBusy, trial==nil, let discovery else { return }
        let epoch=discovery.driver.machine.epoch
        guard discovery.driver.beginTrial(epoch:epoch,ip:ip) else { message="IP đã hết hạn hoặc đang dò. Hãy tìm lại."; refresh(); return }
        trial=Trial(epoch:epoch,ip:ip); sent=false
        message="Đang gửi một lệnh in thử. Không tự gửi lại."
        printer.printTest(ip:format(ip)); refresh()
    }
    func printStatus(_ status:String) {
        guard trial != nil else { return }
        // PRINT PASS means send completion, not paper output or a socket close callback.
        sent = status == "PRINT PASS"
        if sent { message="Đã gửi lệnh. Chỉ xác nhận nếu đúng máy in đã in giấy." }
        else if status.hasPrefix("PRINT FAIL") || status.hasPrefix("TCP FAIL") { message="In thử lỗi; không gửi lại tự động. Thoát hẳn ứng dụng rồi mở lại để thử mới." }
    }
    func confirmPaper() {
        guard let t=trial, sent, let discovery else { return }
        let ok=discovery.driver.finishTrial(epoch:t.epoch,ip:t.ip,sent:true,paper:true)
        trial=nil; sent=false
        message=ok ? "Đã xác nhận giấy và lưu IP cho lần dò sau." : "Mạng, thời hạn hoặc lưu trữ đã thay đổi. Cần tìm và xác nhận lại."
        refresh()
    }
}

@MainActor struct DiscoveryScreen: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @StateObject private var model=LabScreenModel()
    @SwiftUI.State private var selected: Record?
    @SwiftUI.State private var manualIP=""
    @SwiftUI.State private var experimentPassword=""
    @SwiftUI.State private var pendingPrint: UInt32?
    @SwiftUI.State private var paperDialog=false
    private let timer=Timer.publish(every:0.4,on:.main,in:.common).autoconnect()
    private var scanning: Bool { model.experimentBusy || [.searching,.checkingPermission,.resolving].contains(model.machine.state) }
    private var eligible:[Record] { Array(Set(model.records.filter{$0.kind == .local && $0.bound})).sorted { ($0.index,$0.ip,$0.mask) < ($1.index,$1.ip,$1.mask) } }
    var body: some View {
        NavigationStack {
            Form {
                Section("1. Mạng máy in") {
                    Text("Bật Điểm truy cập cá nhân và Tối đa hóa khả năng tương thích. App tìm máy in đã tham gia mạng trước; không cần nhập tên Wi-Fi, BSSID hoặc mật khẩu để dò.")
                    Picker("Mạng cần dò",selection:$selected) {
                        Text("Tự chọn nếu duy nhất").tag(nil as Record?)
                        ForEach(eligible, id: \.self) { (record: Record) in
                            let optionTitle = "\(record.ip) · \(record.mask)"
                            Text(optionTitle).tag(Optional<Record>.some(record))
                        }
                    }.disabled(scanning || model.trial != nil)
                    if eligible.isEmpty { Text("Chưa có interface cục bộ được xác minh.").foregroundStyle(.secondary) }
                    DisclosureGroup("Chẩn đoán interface") {
                        ForEach(Array(Set(model.records)),id:\.self) { r in
                            Text("#\(r.index) · \(r.ip) · \(r.mask) · \(r.kind.rawValue) · \(r.bound ? "có đường ràng buộc" : "chưa ràng buộc")").font(.caption)
                        }
                    }
                    NativeRouteDiagnosticView()
                    Button("Cài đặt quyền Mạng cục bộ") { if let url=URL(string:UIApplication.openSettingsURLString) { openURL(url) } }
                }
                Section("2. Tìm máy in") {
                    Button("Kết nối máy in — tìm trước") { model.search(selection:selected) }.disabled(scanning || model.trial != nil || scenePhase != .active)
                    Button("Hủy tìm kiếm",role:.cancel) { model.cancel() }.disabled(!scanning || model.experimentBusy || model.trial != nil)
                    TextField("IP máy in (thủ công)",text:$manualIP).keyboardType(.numbersAndPunctuation).autocorrectionDisabled().disabled(scanning || model.trial != nil)
                    Button("Kiểm tra IP này") { model.search(selection:selected,manualIP:manualIP) }.disabled(scanning || model.trial != nil || manualIP.isEmpty || scenePhase != .active)
                    Text(statusText).font(.subheadline)
                    if model.machine.state == .noCandidate && connectionDecision == .versionUnknown {
                        Text("Chưa tìm thấy máy in. Có thể dùng chế độ cấp Wi-Fi thử nghiệm V2 sau khi được mở khóa phát hành.").font(.footnote).foregroundStyle(.secondary)
                    }
                    if model.machine.total>0 { ProgressView(value:Double(model.machine.examined),total:Double(model.machine.total)); Text("\(model.machine.examined)/\(model.machine.total) IP") }
                    if let host=model.machine.profile?.host { Text("IP đã lưu (chỉ gợi ý): \(format(host))") }
                }
                Section("3. Cấp Wi-Fi thử nghiệm") {
                    Text("ESP-Touch V2 thử nghiệm · Chỉ nhập mật khẩu. Bật Hotspot của chính iPhone, đưa máy in của bạn vào chế độ chờ. Nếu iOS hỏi quyền Mạng cục bộ, cho phép rồi nhấn lại. Có thể thử kết nối lần đầu ngay cả khi chưa có thiết bị nào trong mạng.")
                    SecureField("Mật khẩu Hotspot", text: $experimentPassword)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .disabled(!model.experimentCanStart || scenePhase != .active)
                    Button("Thử cấp Wi-Fi cho máy in của tôi") {
                        let password = experimentPassword
                        experimentPassword = ""
                        model.startExperiment(password: password, selection: selected)
                    }.disabled(!model.experimentCanStart || experimentPassword.isEmpty || scenePhase != .active)
                    Button("Hủy cấp Wi-Fi", role: .cancel) {
                        experimentPassword = ""; model.cancelExperiment()
                    }.disabled(!model.experimentBusy)
                    if !model.experimentAvailable {
                        Text("Đang khóa truyền thật. Không nhập mật khẩu cho đến khi bản thử nghiệm được phê duyệt.").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section("4. Xác nhận máy in") {
                    if model.machine.candidates.isEmpty { Text("Chưa có IP ứng viên.").foregroundStyle(.secondary) }
                    ForEach(model.machine.candidates,id:\.self) { ip in
                        Button("In thử tại \(format(ip))") { pendingPrint=ip }.disabled(model.experimentBusy || model.machine.state != .candidates || model.trial != nil || scenePhase != .active)
                    }
                    if let t=model.trial {
                        Text("IP đang in thử: \(format(t.ip))")
                        Text(model.sent ? "Đã gửi lệnh in thử" : "Chờ kết quả gửi; chưa xác nhận in thành công.")
                        Button("Đã thấy giấy in đúng máy") { paperDialog=true }.disabled(!model.sent || scenePhase != .active)
                        if !model.sent { Text("Nếu bị treo hoặc lỗi, thoát hẳn app trước khi thử lại. App không tự gửi lại.").font(.caption) }
                    }
                    if let ready=model.readyIP { Label("Đã xác nhận: \(ready)",systemImage:"checkmark.circle") }
                    if model.storageError { Text("Lỗi lưu cấu hình. Không cấp IP sẵn sàng.").foregroundStyle(.red) }
                    Text(model.message).font(.footnote)
                }
            }.navigationTitle("Xprinter Hotspot Lab")
        }
        .onAppear { if scenePhase == .active { model.foreground(true) }; model.refresh() }
        .onChange(of:scenePhase) { phase in
            if phase == .active { model.foreground(true) }
            else {
                experimentPassword = ""; model.cancelExperiment()
                if phase == .background { model.foreground(false); pendingPrint=nil; paperDialog=false }
            }
            // Discovery may keep waiting during a permission prompt; ESP-Touch is
            // intentionally cancelled on inactive, and requires a fresh explicit tap.
        }
        .onDisappear { experimentPassword = ""; model.cancelExperiment() }
        .onReceive(timer) { _ in if scenePhase == .active { model.refresh(); if let selected,!eligible.contains(selected) { self.selected=nil } } }
        .onReceive(model.printer.$status) { model.printStatus($0) }
        .alert("Gửi một lệnh in thử?",isPresented:Binding(get:{pendingPrint != nil},set:{if !$0 { pendingPrint=nil }})) {
            Button("In thử") { if let ip=pendingPrint,scenePhase == .active { model.testPrint(ip) }; pendingPrint=nil }
            Button("Hủy",role:.cancel) { pendingPrint=nil }
        } message: { Text("Chỉ dùng với máy in của anh. IP mở cổng 9100 chưa chứng minh danh tính.") }
        .alert("Xác nhận giấy đã in",isPresented:$paperDialog) {
            Button("Xác nhận") { if scenePhase == .active { model.confirmPaper() } }
            Button("Chưa in",role:.cancel) {}
        } message: { Text("Xác nhận nếu đúng máy in đã thực sự in tờ giấy thử.") }
    }
    private var connectionDecision: AutoConnectDecision {
        // Actual hosted identity and firmware version are not yet verified on this device.
        // The strict mode remains unchanged; the explicit experiment has independent gates.
        let scan:AutoConnectScan
        switch model.machine.state {
        case .idle,.cancelled: scan = .notStarted
        case .searching,.checkingPermission,.resolving: scan = .running
        case .candidates,.ready: scan = .candidate
        case .noCandidate: scan = .none
        default: scan = .uncertain
        }
        return autoConnectDecision(scan:scan,version:nil,identity:nil,host:nil)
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
