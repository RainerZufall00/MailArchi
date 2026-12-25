import Foundation

/// A header that something in front of the server asks for, like the service token of Cloudflare Access.
public struct ExtraHeader: Codable, Hashable, Sendable {
    public let name: String
    public let value: String

    /// Nil if it can't be sent, or if it would replace a header the app needs itself.
    public init?(name: String, value: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        // Letters, digits and the few signs that HTTP allows in names. No line breaks in the value, they start a new header.
        guard name.wholeMatch(of: #/[A-Za-z0-9!#$%&'*+.^_`|~-]+/#) != nil, !value.isEmpty,
              value.unicodeScalars.allSatisfy({ $0.isASCII && !CharacterSet.controlCharacters.contains($0) }),
              !Self.reserved.contains(name.lowercased()) else { return nil }
        self.name = name
        self.value = value
    }

    private static let reserved: Set = ["authorization", "host", "content-length", "connection"]
}
