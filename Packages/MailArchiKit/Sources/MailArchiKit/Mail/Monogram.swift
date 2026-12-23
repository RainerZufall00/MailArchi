import Foundation

/// Two letters and a colour that stand for a sender. Made from the address, because the API sends no
/// names, and logos from the web would tell third parties who writes to the user.
public struct Monogram: Hashable, Sendable {
    public static let colorCount = 6

    public let letters: String
    /// 0 up to `colorCount`. The same sender always gets the same colour.
    public let colorIndex: Int

    /// Providers whose domain says nothing about the person writing.
    private static let mailboxProviders: Set<String> = [
        "aol", "arcor", "freenet", "gmail", "gmx", "googlemail", "hotmail", "icloud", "live", "mac", "mail",
        "mailbox", "me", "msn", "outlook", "posteo", "proton", "protonmail", "t-online", "web", "yahoo"
    ]

    public init(address: String) {
        let parts = address.lowercased().split(separator: "@", maxSplits: 1)
        // "rechnung@mail.hellstrom.example" is about "hellstrom".
        let labels = parts.last?.split(separator: ".") ?? []
        let company = labels.dropLast().last ?? labels.last ?? ""
        let isPerson = parts.count < 2 || Self.mailboxProviders.contains(String(company))
        let name = isPerson ? (parts.first ?? "") : company

        let words = name.split { !$0.isLetter }
        let letters = if words.count > 1 {
            String([words[0].first, words[1].first].compactMap(\.self))
        } else {
            String(words.first?.prefix(2) ?? "")
        }
        self.letters = letters.isEmpty ? "?" : letters.uppercased()
        // Swift's own hash changes with every launch. FNV-1a doesn't.
        let hash = (isPerson ? address.lowercased() : String(company)).utf8
            .reduce(UInt32(2_166_136_261)) { ($0 ^ UInt32($1)) &* 16_777_619 }
        colorIndex = Int(hash % UInt32(Self.colorCount))
    }
}
