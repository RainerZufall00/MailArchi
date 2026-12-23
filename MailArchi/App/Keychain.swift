import Foundation
import Security

/// Keeps the API keys. They stay on this device and are only readable while it is unlocked.
enum Keychain {
    private static let service = "api-key"

    private static func query(for id: UUID? = nil) -> [CFString: Any] {
        var query: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: service]
        query[kSecAttrAccount] = id?.uuidString
        return query
    }

    static func save(_ key: String, for id: UUID) -> Bool {
        var item = query(for: id)
        SecItemDelete(item as CFDictionary)
        item[kSecValueData] = Data(key.utf8)
        item[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    static func key(for id: UUID) -> String? {
        var item = query(for: id)
        item[kSecReturnData] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(item as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    static func removeAll() {
        SecItemDelete(query() as CFDictionary)
    }
}
