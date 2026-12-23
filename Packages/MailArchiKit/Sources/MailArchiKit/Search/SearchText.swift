import Foundation

/// Turns what a user types into a query the server understands.
///
/// The server's parser silently drops what it can't read: `AW:Rechnung` finds every mail in the archive
/// and `R&D` finds none. The rules here were measured against a running server, see
/// `SearchTextTests` and `LiveServerTests`.
enum SearchText {
    /// Fields the server can search on their own.
    private static let fields: Set<String> = ["subject", "body", "from", "to"]

    /// Characters that break a word or the whole query on the server.
    private static let unreadable = CharacterSet(charactersIn: "&|!():*<>'\\\"")

    static func serverQuery(for input: String) -> String {
        var input = Substring(input.replacing(#/https?:\/\//#.ignoresCase(), with: ""))
        var parts: [String] = []
        while let part = nextPart(of: &input) { parts.append(part) }
        return parts.filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// `field:"value"`. Inside the quotes the server takes the value literally.
    static func field(_ name: String, _ value: String) -> String {
        let value = value.replacingOccurrences(of: "\"", with: " ").trimmingCharacters(in: .whitespaces)
        return value.isEmpty ? "" : "\(name):\"\(value)\""
    }

    /// Takes the next field, phrase or word off the input. Returns nil at the end.
    private static func nextPart(of input: inout Substring) -> String? {
        input = input.drop(while: \.isWhitespace)
        guard !input.isEmpty else { return nil }

        if let match = input.prefixMatch(of: #/(\w+):(?:"([^"]*)"|([^\s"]*))/#),
           fields.contains(match.1.lowercased()) {
            input = input[match.range.upperBound...]
            return field(match.1.lowercased(), String(match.2 ?? match.3 ?? ""))
        }
        if let match = input.prefixMatch(of: #/"([^"]*)"/#) {
            input = input[match.range.upperBound...]
            return phrase(String(match.1))
        }
        let word = input.prefix { !$0.isWhitespace }
        input = input[word.endIndex...]
        return words(String(word))
    }

    /// The server can't match a phrase that contains an unreadable character, so such a phrase becomes single words.
    private static func phrase(_ text: String) -> String {
        guard text.rangeOfCharacter(from: unreadable) == nil else { return words(text) }
        let text = text.trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? "" : "\"\(text)\""
    }

    private static func words(_ text: String) -> String {
        text.components(separatedBy: unreadable)
            .flatMap { $0.split(whereSeparator: \.isWhitespace) }
            // A lone dash or comma is no word, and the server would search for nothing.
            .filter { $0.contains { $0.isLetter || $0.isNumber } }
            .joined(separator: " ")
    }
}
