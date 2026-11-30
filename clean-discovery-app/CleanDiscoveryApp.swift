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
    func foreground(_ value: Bool) { discovery?.foreground(value); refresh() }
    func refresh() {
        guard let discovery else { return }
        let d=discovery.driver
        records=discovery.records().sorted { ($0.index,$0.ip,$0.mask) < ($1.index,$1.ip,$1.mask) }
        machine=d.machine; readyIP=d.handoff().map(format); storageError=d.storageError
    }
    func search(selection: Record?, manualIP: String? = nil) {
        guard trial==nil, let discovery else { return }
        let r=resolve(discovery.records(),selection:selection)
        switch r {
        case .failure(let reason): message="Chưa xác minh được mạng: \(reason). Kiểm tra Hotspot và chọn đúng mạng."; discovery.driver.cancel()
        case .success:
            let ok=discovery.driver.search(authorized:true,selection:selection,manualIP:manualIP)
            message=ok ? "Đang kiểm tra mạng đã chọn. Có thể iOS sẽ hỏi quyền Mạng cục bộ." : "Không bắt đầu được. Kiểm tra IP hoặc chờ kết nối trước đóng."
        }
        refresh()
    }
    func cancel() { guard trial==nil else { return }; discovery?.driver.cancel(); refresh() }
    func testPrint(_ ip: UInt32) {
        guard trial==nil, let discovery else { return }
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
    @State private var selected: Record?
    @State private var manualIP=""
    @State private var pendingPrint: UInt32?
    @State private var paperDialog=false
    private let timer=Timer.publish(every:0.4,on:.main,in:.common).autoconnect()
    private var scanning: Bool { [.searching,.checkingPermission].contains(model.machine.state) }
    private var eligible:[Record] { Array(Set(model.records.filter{$0.kind == .local && $0.bound})).sorted { ($0.index,$0.ip,$0.mask) < ($1.index,$1.ip,$1.mask) } }
    var body: some View {
        NavigationStack {
            Form {
                Section("1. Mạng máy in") {
                    Text("Bật Điểm truy cập cá nhân và Tối đa hóa khả năng tương thích. App tìm máy in đã tham gia mạng trước; không cần nhập tên Wi-Fi, BSSID hoặc mật khẩu để dò.")
                    Picker("Mạng cần dò",selection:$selected) {
                        Text("Tự chọn nếu duy nhất").tag(nil as Record?)
                        ForEach(eligible,id:\.self) { r in Text("\(r.ip) · \(r.mask)").tag(Optional(r)) }
                    }.disabled(scanning || model.trial != nil)
                    if eligible.isEmpty { Text("Chưa có interface cục bộ được xác minh.").foregroundStyle(.secondary) }
                    DisclosureGroup("Chẩn đoán interface") {
                        ForEach(Array(Set(model.records)),id:\.self) { r in
                            Text("#\(r.index) · \(r.ip) · \(r.mask) · \(r.kind.rawValue) · \(r.bound ? "có đường ràng buộc" : "chưa ràng buộc")").font(.caption)
                        }
                    }
                    Button("Cài đặt quyền Mạng cục bộ") { if let url=URL(string:UIApplication.openSettingsURLString) { openURL(url) } }
                }
                Section("2. Tìm máy in") {
                    Button("Kết nối máy in — tìm trước") { model.search(selection:selected) }.disabled(scanning || model.trial != nil || scenePhase != .active)
                    Button("Hủy tìm kiếm",role:.cancel) { model.cancel() }.disabled(!scanning || model.trial != nil)
                    TextField("IP máy in (thủ công)",text:$manualIP).keyboardType(.numbersAndPunctuation).autocorrectionDisabled().disabled(scanning || model.trial != nil)
                    Button("Kiểm tra IP này") { model.search(selection:selected,manualIP:manualIP) }.disabled(scanning || model.trial != nil || manualIP.isEmpty || scenePhase != .active)
                    Text(statusText).font(.subheadline)
                    if model.machine.state == .noCandidate && connectionDecision == .versionUnknown {
                        Text("Chưa tìm thấy máy in. Cấp Wi-Fi tự động chưa khả dụng: cần xác minh phiên bản ESP-Touch và điểm phát Wi-Fi. Chưa cần nhập mật khẩu.").font(.footnote).foregroundStyle(.secondary)
                    }
                    if model.machine.total>0 { ProgressView(value:Double(model.machine.examined),total:Double(model.machine.total)); Text("\(model.machine.examined)/\(model.machine.total) IP") }
                    if let host=model.machine.profile?.host { Text("IP đã lưu (chỉ gợi ý): \(format(host))") }
                }
                Section("3. Xác nhận máy in") {
                    if model.machine.candidates.isEmpty { Text("Chưa có IP ứng viên.").foregroundStyle(.secondary) }
                    ForEach(model.machine.candidates,id:\.self) { ip in
                        Button("In thử tại \(format(ip))") { pendingPrint=ip }.disabled(model.machine.state != .candidates || model.trial != nil || scenePhase != .active)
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
            else if phase == .background { model.foreground(false); pendingPrint=nil; paperDialog=false }
            // .inactive may be the local network permission prompt; do not cancel it.
        }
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
        // Never expose a password input or start UDP provisioning on guessed evidence.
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
