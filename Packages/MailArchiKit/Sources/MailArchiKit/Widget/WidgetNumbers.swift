import Foundation
#if canImport(Security)
import Security
#endif

/// What the widget shows. Only numbers, because everyone who holds the device can see it, without Face ID.
public struct WidgetNumbers: Codable, Hashable, Sendable {
    public var mails: Int
    public var attachments: Int
    public var counted: Date

    public init(mails: Int, attachments: Int, counted: Date) {
        self.mails = mails
        self.attachments = attachments
        self.counted = counted
    }
}

#if canImport(Security)
/// App and widget share the numbers through the keychain. An app group is the usual way, but it has to be registered
/// with Apple first. This needs nothing.
extension WidgetNumbers {
    /// Nil if the target lacks the name of the shared part of the keychain. It also has to be in its entitlements.
    private static var entry: [CFString: Any]? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "SharedKeychain") as? String else { return nil }
        return [kSecClass: kSecClassGenericPassword, kSecAttrService: "widget-numbers", kSecAttrAccessGroup: group]
    }

    public static func load() -> WidgetNumbers? {
        guard var entry else { return nil }
        entry[kSecReturnData] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(entry as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(WidgetNumbers.self, from: data)
    }

    /// Nil removes them.
    public static func save(_ numbers: WidgetNumbers?) {
        guard var entry else { return }
        SecItemDelete(entry as CFDictionary)
        guard let numbers else { return }
        entry[kSecValueData] = try? JSONEncoder().encode(numbers)
        // The widget is also on the lock screen.
        entry[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(entry as CFDictionary, nil)
    }
}
#endif

/// The places in the app that the widget leads to.
public enum AppLink: String, CaseIterable, Sendable {
    case search, overview

    public init?(_ url: URL) {
        guard url.scheme == "mailarchi", let link = AppLink(rawValue: url.host() ?? "") else { return nil }
        self = link
    }

    public var url: URL {
        var components = URLComponents()
        components.scheme = "mailarchi"
        components.host = rawValue
        return components.url!
    }
}
