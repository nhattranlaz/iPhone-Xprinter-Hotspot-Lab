import Foundation

@main struct ContractCases33 {
    @MainActor static func main() {
        var n=0
        func check(_ label: String, _ pass: Bool) {
            guard pass else { fatalError("FAIL \(label)") }; n += 1; print("PASS \(label)")
        }
        func decide(_ s: String = "Test SSID", _ p: String = "testpass", active: Bool = true,
                    busy: Bool = false, release: Bool = true, route: Bool = true,
                    mode: Bool = true, owner: Bool = true) -> ProvisionDecision33 {
            ProvisionDecision33.evaluate(ssid:s,password:p,active:active,busy:busy,
                releaseAuthorized:release,targetVerified:route,modeVerified:mode,ownerAvailable:owner)
        }
        check("valid fields", ProvisionFormPolicy.validFields(ssid:"Test",password:"testpass"))
        check("empty SSID",decide("") == .invalidFields)
        check("short password",decide("Test","1234567") == .invalidFields)
        check("NUL SSID",decide("A\0B") == .invalidFields)
        check("NUL password",decide("Test","1234567\0") == .invalidFields)
        check("32 byte SSID",decide(String(repeating:"a",count:32)) == .ready)
        check("33 byte SSID",decide(String(repeating:"a",count:33)) == .invalidFields)
        check("UTF8 bytes valid",decide("Mạng thử") == .ready)
        check("UTF8 bytes too long",decide(String(repeating:"ệ",count:11)) == .invalidFields)
        check("63 byte password",decide("Test",String(repeating:"x",count:63)) == .ready)
        check("64 byte password",decide("Test",String(repeating:"x",count:64)) == .invalidFields)
        check("space not silently trimmed",decide(" Test "," pass123 ") == .ready)
        check("inactive",decide(active:false) == .inactive)
        check("busy",decide(busy:true) == .busy)
        check("release locked even with all evidence",decide(release:false) == .releaseLocked)
        check("unknown route",decide(route:false) == .targetUnverified)
        check("unknown mode",decide(mode:false) == .modeUnverified)
        check("no owner",decide(owner:false) == .ownerUnavailable)
        check("only ready with all evidence",decide() == .ready)
        check("UI button ignores runtime route/release",ProvisionFormPolicy.canSubmit(ssid:"Test",password:"testpass",active:true,busy:false))
        check("UI button inactive",!ProvisionFormPolicy.canSubmit(ssid:"Test",password:"testpass",active:false,busy:false))
        check("UI button busy",!ProvisionFormPolicy.canSubmit(ssid:"Test",password:"testpass",active:true,busy:true))
        print("TOTAL \(n)/22")
    }
}
