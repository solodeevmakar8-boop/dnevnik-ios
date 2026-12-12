// Swift 5.10 / iOS 17 — minimal Keychain wrapper for session tokens
import Foundation
import Security

enum Keychain {
    private static let service = "ru.dnevnik.app"

    private static func base(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: key]
    }

    static func set(_ value: String, for key: String) {
        SecItemDelete(base(key) as CFDictionary)
        var attrs = base(key)
        attrs[kSecValueData as String] = Data(value.utf8)
        // AfterFirstUnlock: readable by background refresh while the phone is locked.
        attrs[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(attrs as CFDictionary, nil)
    }

    static func get(_ key: String) -> String? {
        var q = base(key)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete(_ key: String) { SecItemDelete(base(key) as CFDictionary) }
}
