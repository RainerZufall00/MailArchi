import Foundation

/// A sentence like "Rechnung von der Telekom letzten Sommer" on its way to becoming a search.
///
/// The time expression is found here. Sender and keywords come from a language model, which only gets to
/// see `remainder`, and whose answer is checked against the sentence before it is used.
public struct SentenceQuery: Sendable {
    public let period: Period?
    /// The sentence without its time expression.
    public let remainder: String

    public init(_ sentence: String, now: MailDate = .now()) {
        let phrase = PeriodPhrase(in: sentence, now: now)
        period = phrase?.period
        var rest = sentence
        if let phrase { rest.replaceSubrange(phrase.range, with: " ") }
        remainder = rest.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// Builds the search from what the model found. Anything it made up is dropped.
    public func request(sender: String?, keywords: [String]) -> SearchRequest {
        let name = Self.words(in: sender ?? "").filter { position(of: $0) != nil }
        // Addresses contain no spaces, so only one word can match. Names end with the telling one.
        let sender = name.last.flatMap { isSender($0) ? $0.lowercased() : nil }
        var seen: Set<String> = sender.map { [$0] } ?? []
        let keywords = ((sender == nil ? name : []) + keywords.flatMap(Self.words))
            .filter { position(of: $0) != nil && seen.insert($0.lowercased()).inserted }
        return SearchRequest(text: keywords.joined(separator: " "), sender: sender, period: period)
    }

    /// Whether the sentence says that this is who wrote, as in "von Petra" or "Was hat Petra geschrieben?".
    ///
    /// The model takes every name for a sender. But "Kicker 2026" is about Kicker, whoever sent it.
    private func isSender(_ name: String) -> Bool {
        let words = Self.words(in: remainder).map { $0.lowercased() }
        guard let position = position(of: name) else { return false }
        // There may be more words in between: "von der Deutschen Telekom".
        return !Self.sendingWords.isDisjoint(with: words[max(0, position - 3)..<position])
            || !Self.writingWords.isDisjoint(with: words)
    }

    private static let sendingWords: Set = ["von", "vom", "der", "des", "bei", "beim", "mit", "from", "by", "with"]
    private static let writingWords: Set = [
        "geschrieben", "schrieb", "schreibt", "geschickt", "schickte", "schickt", "gesendet", "gemailt",
        "write", "wrote", "written", "writes", "send", "sent", "sends"
    ]

    /// Where the sentence has this word, maybe with another ending: the model turns "Rechnungen" into "Rechnung".
    private func position(of word: String) -> Int? {
        let word = word.lowercased()
        let stem = word.prefix(max(4, word.count - 3))
        return Self.words(in: remainder).map { $0.lowercased() }
            .firstIndex { $0.hasPrefix(stem) || (word.hasPrefix($0) && $0.count >= 4) }
    }

    private static func words(in text: String) -> [String] {
        text.split { !$0.isLetter && !$0.isNumber && $0 != "-" }.map(String.init)
    }
}

/// The server knows only the addresses of senders. "Petra" isn't in `pm77@mailbox.example`, but people sign their
/// mails. And a word is compared with the beginning of an address, so "hellstrom" as a word doesn't find
/// `rechnung@hellstrom.example`, but as a sender it does.
extension SearchRequest {
    /// The same search with the sender as an ordinary word.
    public var withSenderAsWord: SearchRequest? {
        guard let sender else { return nil }
        var request = self
        request.sender = nil
        request.direction = direction ?? .incoming
        request.text = [text, sender].filter { !$0.isEmpty }.joined(separator: " ")
        return request
    }

    /// The same search with its only word as the sender.
    public var withWordAsSender: SearchRequest? {
        guard sender == nil, !text.isEmpty, text.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" }) else { return nil }
        var request = self
        request.sender = text
        request.text = ""
        return request
    }
}

extension ArchiveAPI {
    /// The search for a sentence, with a sender only if the archive has mails from an address like that.
    /// Otherwise the name becomes a word, which finds far more than nothing.
    public func search(for sentence: SearchRequest) async -> SearchRequest {
        guard let alternative = sentence.withSenderAsWord, (try? await count(sentence)) == 0 else { return sentence }
        return alternative
    }
}
