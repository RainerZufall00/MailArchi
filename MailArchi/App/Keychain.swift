import Foundation
import Security

/// Keeps the secrets of the servers. They stay on this device and are only readable while it is unlocked.
enum Keychain {
    enum Item: String, CaseIterable {
        case key = "api-key"
        /// For a login in front of the server.
        case headers = "extra-headers"
    }

    private static func query(for item: Item, of server: UUID? = nil) -> [CFString: Any] {
        var query: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: item.rawValue]
        query[kSecAttrAccount] = server?.uuidString
        return query
    }

    static func save(_ secret: Data, as item: Item, of server: UUID) -> Bool {
        var entry = query(for: item, of: server)
        SecItemDelete(entry as CFDictionary)
        entry[kSecValueData] = secret
        entry[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(entry as CFDictionary, nil) == errSecSuccess
    }

    static func read(_ item: Item, of server: UUID) -> Data? {
        var entry = query(for: item, of: server)
        entry[kSecReturnData] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(entry as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    static func removeAll() {
        for item in Item.allCases { SecItemDelete(query(for: item) as CFDictionary) }
    }
}
