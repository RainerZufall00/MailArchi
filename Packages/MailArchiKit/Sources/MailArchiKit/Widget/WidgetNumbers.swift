import Foundation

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

    private static let key = "numbers"

    /// The defaults that app and widget share. Their name has to be in the entitlements of both.
    private static var defaults: UserDefaults? {
        (Bundle.main.object(forInfoDictionaryKey: "AppGroup") as? String).flatMap(UserDefaults.init(suiteName:))
    }

    public static func load() -> WidgetNumbers? {
        defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(WidgetNumbers.self, from: $0) }
    }

    /// Nil removes them.
    public static func save(_ numbers: WidgetNumbers?) {
        defaults?.set(numbers.flatMap { try? JSONEncoder().encode($0) }, forKey: key)
    }
}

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
