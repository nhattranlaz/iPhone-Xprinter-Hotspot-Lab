#if os(iOS)
import Foundation
import Security

enum WiFiKeychain44 {
    struct Credentials: Codable { let ssid: String; let password: String }
    private static let service = "com.nhattranlaz.xprinterhotspotlab.wifi44"
    private static var query: [String: Any] {
        [kSecClass as String:kSecClassGenericPassword, kSecAttrService as String:service,
         kSecAttrAccount as String:"last-entered", kSecAttrSynchronizable as String:false]
    }
    static func load() -> (Credentials?, OSStatus) {
        var q=query
        q[kSecReturnData as String]=true
        q[kSecMatchLimit as String]=kSecMatchLimitOne
        var result: CFTypeRef?
        let status=SecItemCopyMatching(q as CFDictionary,&result)
        guard status==errSecSuccess else { return (nil,status) }
        guard let data=result as? Data, let value=try? JSONDecoder().decode(Credentials.self,from:data) else {
            return (nil,errSecDecode)
        }
        return (value,errSecSuccess)
    }
    static func save(ssid:String,password:String) -> OSStatus {
        guard let bytes=try? JSONEncoder().encode(Credentials(ssid:ssid,password:password)) else { return errSecParam }
        let attrs:[String:Any]=[kSecValueData as String:bytes,kSecAttrAccessible as String:kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let status=SecItemUpdate(query as CFDictionary,attrs as CFDictionary)
        guard status==errSecItemNotFound else { return status }
        var q=query
        attrs.forEach { q[$0.key]=$0.value }
        return SecItemAdd(q as CFDictionary,nil)
    }
}
#endif
