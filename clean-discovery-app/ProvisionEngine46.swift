import Foundation

// Evidence is provided by an independently verified caller, never inferred from Discovery.
struct VerifiedProvisionMode33 {
    let version: WireVersion
    let identity: WireIdentity
}
enum ProvisionResult33 {
    case rejected(ProvisionDecision33)
    case host(HostUpdate)
    var accepted: Bool {
        if case .host(let update) = self { return update.status == .waiting || update.status == .sending }
        return false
    }
    var message: String {
        switch self {
        case .rejected(let reason):
            switch reason {
            case .invalidFields: return "Kiểm tra tên Wi-Fi và mật khẩu."
            case .inactive: return "Mở ứng dụng để cấp Wi-Fi."
            case .busy: return "Đang bận. Chờ thao tác hiện tại kết thúc."
            case .releaseLocked: return "Chưa thể cấp Wi-Fi. Chức năng kết nối đang chờ hoàn thiện; chưa gửi dữ liệu."
            case .targetUnverified: return "Chưa xác minh được mạng Hotspot; chưa gửi dữ liệu."
            case .modeUnverified: return "Chưa xác minh chế độ cấp Wi-Fi; chưa gửi dữ liệu."
            case .ownerUnavailable,.ready: return "Chưa sẵn sàng cấp Wi-Fi; chưa gửi dữ liệu."
            }
        case .host(let update):
            switch update.status {
            case .idle: return "Sẵn sàng kết nối"
            case .waiting: return "Đang chuẩn bị cấp Wi-Fi"
            case .sending: return "Đang cấp Wi-Fi"
            case .acknowledged: return "Đã nhận phản hồi; chưa xác nhận máy in."
            case .timeout: return "Hết thời gian cấp Wi-Fi; chưa xác nhận kết nối."
            case .cancelled: return "Đã hủy cấp Wi-Fi."
            case .failed(.close): return "Chưa xác nhận đóng kết nối. Thoát hẳn ứng dụng."
            case .failed: return "Không thể cấp Wi-Fi. Xem cài đặt nâng cao."
            }
        }
    }
}
@MainActor enum ProvisionEngine33 {
    // Synchronous plan factory: no password or SSID captured by a retained callback.
    // A future runtime owner must arbitrate all network/print operations and supply
    // freshly verified target/mode and release approval. Task 33 app supplies none.
    static func submit(ssid: String, password: String, active: Bool, busy: Bool,
                       releaseAuthorized: Bool, verifiedTarget: HostRoute?,
                       mode: VerifiedProvisionMode33?, owner: HostRouteOwner46?) -> ProvisionResult33 {
        let decision = ProvisionDecision33.evaluate(ssid:ssid,password:password,active:active,busy:busy,
            releaseAuthorized:releaseAuthorized,targetVerified:verifiedTarget?.valid == true,
            modeVerified:mode != nil,ownerAvailable:owner != nil)
        guard decision == .ready else { return .rejected(decision) }
        guard let target=verifiedTarget, let mode, let owner else { return .rejected(.ownerUnavailable) }
        // Preserve quarantine evidence; a rejected repeat must not mask an uncertain close.
        if owner.update.status == .failed(.close) { return .host(owner.update) }
        return .host(owner.start(version:mode.version,verifiedTarget:target) { mark in
            try WireEncoder.make(mode.version,ssid:ssid,password:password,identity:mode.identity,
                                 senderIPv4:target.bytes,portMark:mark)
        })
    }
}
