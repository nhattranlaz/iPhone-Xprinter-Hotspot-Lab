import Foundation

// UI contract only. No network APIs or stored credentials.
enum ProvisionFormPolicy {
    static func validFields(ssid: String, password: String) -> Bool {
        (1...32).contains(ssid.utf8.count) && (8...63).contains(password.utf8.count) &&
        !ssid.utf8.contains(0) && !password.utf8.contains(0)
    }
    static func canSubmit(ssid: String, password: String, active: Bool, busy: Bool) -> Bool {
        active && !busy && validFields(ssid:ssid,password:password)
    }
}
enum ProvisionDecision33: Equatable {
    case invalidFields, inactive, busy, releaseLocked, targetUnverified, modeUnverified, ownerUnavailable, ready
    static func evaluate(ssid: String, password: String, active: Bool, busy: Bool,
                         releaseAuthorized: Bool, targetVerified: Bool, modeVerified: Bool,
                         ownerAvailable: Bool) -> Self {
        guard ProvisionFormPolicy.validFields(ssid:ssid,password:password) else { return .invalidFields }
        guard active else { return .inactive }
        guard !busy else { return .busy }
        guard releaseAuthorized else { return .releaseLocked }
        guard targetVerified else { return .targetUnverified }
        guard modeVerified else { return .modeUnverified }
        guard ownerAvailable else { return .ownerUnavailable }
        return .ready
    }
}
