import Foundation

/// The address of a Mail-Archiver server, checked and cleaned up.
public struct ServerAddress: Codable, Hashable, Sendable {
    public enum Problem: Error, Hashable, Sendable {
        case invalid
        /// Unencrypted connections are only allowed inside the local network.
        case needsHTTPS
    }

    public let url: URL

    /// Accepts what people type or paste: with or without `https://`, with a trailing slash or a page of the web interface.
    public init(_ input: String) throws(Problem) {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains(where: \.isWhitespace) else { throw .invalid }
        if !text.contains("://") {
            // Servers in the local network rarely have a certificate, all others should.
            let isLocal = URLComponents(string: "http://" + text)?.host.map(Self.isLocal(host:)) ?? false
            text = (isLocal ? "http://" : "https://") + text
        }
        guard var parts = URLComponents(string: text), let host = parts.host, !host.isEmpty,
              let scheme = parts.scheme?.lowercased(), ["http", "https"].contains(scheme) else { throw .invalid }
        guard scheme == "https" || Self.isLocal(host: host) else { throw .needsHTTPS }

        parts.scheme = scheme
        parts.user = nil
        parts.password = nil
        parts.query = nil
        parts.fragment = nil
        for page in ["/api/v1", "/Emails", "/Auth/Login"] {
            if let range = parts.path.range(of: page, options: .caseInsensitive) {
                parts.path = String(parts.path[..<range.lowerBound])
            }
        }
        while parts.path.hasSuffix("/") { parts.path.removeLast() }
        guard let url = parts.url else { throw .invalid }
        self.url = url
    }

    public var isEncrypted: Bool { url.scheme == "https" }

    /// The page of a mail in the web interface, where it can be restored or deleted.
    public func webPage(ofMail id: Int) -> URL {
        url.appending(path: "Emails/Details/\(id)")
    }

    /// Whether a host can only be inside the user's own network.
    static func isLocal(host: String) -> Bool {
        let host = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        if host.contains(":") {
            return host == "::1" || ["fe80:", "fc", "fd"].contains { host.hasPrefix($0) }
        }
        let numbers = host.split(separator: ".", omittingEmptySubsequences: false).map { UInt8($0) }
        if numbers.count == 4, let first = numbers[0], let second = numbers[1], numbers.allSatisfy({ $0 != nil }) {
            return switch (first, second) {
            case (10, _), (127, _), (192, 168), (172, 16...31), (169, 254): true
            default: false
            }
        }
        // A name without a dot, or in one of the domains reserved for local networks.
        return !host.contains(".")
            || [".local", ".lan", ".home.arpa", ".internal", ".fritz.box"].contains { host.hasSuffix($0) }
    }
}
