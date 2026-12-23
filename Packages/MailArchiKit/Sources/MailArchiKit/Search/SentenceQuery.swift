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
        let sentenceWords = Self.words(in: remainder)
        let isInSentence = { (word: String) in
            // Base forms differ at the end: the model turns "Rechnungen" into "Rechnung".
            let stem = word.prefix(max(4, word.count - 3))
            return sentenceWords.contains { $0.hasPrefix(stem) || (word.hasPrefix($0) && $0.count >= 4) }
        }
        // Addresses contain no spaces, so only one word can match. Names end with the telling one.
        let sender = Self.words(in: sender ?? "").last(where: isInSentence)
        var seen: Set<String> = sender.map { [$0] } ?? []
        let keywords = keywords
            .flatMap { $0.split(whereSeparator: \.isWhitespace) }
            .filter { word in
                let key = word.lowercased()
                return isInSentence(key) && seen.insert(key).inserted
            }
        return SearchRequest(text: keywords.joined(separator: " "), sender: sender, period: period)
    }

    private static func words(in text: String) -> [String] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber && $0 != "-" }.map(String.init)
    }
}

extension SearchRequest {
    /// The same search with the sender as an ordinary word. The API can't search senders by name, but
    /// people sign their mails.
    public var withSenderAsWord: SearchRequest? {
        guard let sender else { return nil }
        var request = self
        request.sender = nil
        request.text = [text, sender].filter { !$0.isEmpty }.joined(separator: " ")
        return request
    }
}
