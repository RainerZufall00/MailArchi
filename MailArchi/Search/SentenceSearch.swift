import Foundation
import FoundationModels
import MailArchiKit

/// Turns a sentence into a search with Apple's on-device model. The model only ever sees the sentence,
/// never a mail, and nothing leaves the device.
nonisolated enum SentenceSearch {
    struct NothingFound: Error {}

    @Generable
    struct Parts {
        @Guide(description: "The person or company that sent the mail, copied from the text. Empty if the text names none.")
        var sender: String

        @Guide(description: "What the mail is about: the important nouns from the text in their singular form. Never the sender, never words like 'mail', 'from' or 'the'.",
               .maximumCount(4))
        var keywords: [String]
    }

    private static let instructions = """
        You turn a request for an old mail, in German or English, into search terms.

        Rules you must follow:
        - Use only words from the text. Never add or translate anything.
        - Write every keyword in its singular base form: "Rechnungen" becomes "Rechnung".
        - A sender usually follows "von", "vom", "from" or "by". It is not a keyword.
        - A name without such a word is a keyword, not a sender.
        - Leave out filler words and words that only mean a message: Mail, E-Mail, Nachricht, message.

        Examples:
        "Rechnungen von der Telekom" → sender "Telekom", keywords ["Rechnung"]
        "die Mail mit den Impfterminen für Emma" → sender "", keywords ["Impftermin", "Emma"]
        "Kicker" → sender "", keywords ["Kicker"]
        "offer from Miller about the roof" → sender "Miller", keywords ["offer", "roof"]
        """

    static var isAvailable: Bool { obstacle == nil }

    /// Why this device can't do it, and what helps. Nil if it can.
    static var obstacle: LocalizedStringResource? {
        #if DEBUG
        if isFaked { return nil }
        #endif
        let model = SystemLanguageModel.default
        switch model.availability {
        case .available:
            return model.supportsLocale() ? nil : "Das Sprachmodell von Apple kann deine Sprache noch nicht."
        case .unavailable(.appleIntelligenceNotEnabled):
            return "Schalte dafür in den iOS-Einstellungen Apple Intelligence ein."
        case .unavailable(.modelNotReady):
            return "iOS lädt das Sprachmodell noch. Das kann nach dem Einschalten von Apple Intelligence eine Weile dauern."
        case .unavailable:
            return "Dieses Gerät unterstützt Apple Intelligence nicht. Die normale Suche funktioniert trotzdem."
        }
    }

    static func request(for sentence: String, now: MailDate = .now()) async throws -> SearchRequest {
        let query = SentenceQuery(sentence, now: now)
        var parts = Parts(sender: "", keywords: [])
        // "letztes Jahr" is complete without the model.
        if !query.remainder.isEmpty { parts = try await askModel(about: query.remainder) }
        let request = query.request(sender: parts.sender, keywords: parts.keywords)
        guard request != SearchRequest() else { throw NothingFound() }
        return request
    }

    private static func askModel(about text: String) async throws -> Parts {
        #if DEBUG
        if isFaked { return Parts(sender: "Hellstrom", keywords: [text.lowercased().contains("invoice") ? "invoice" : "Rechnung"]) }
        #endif
        // Always the same answer for the same sentence.
        let options = GenerationOptions(samplingMode: .greedy)
        let session = LanguageModelSession(instructions: instructions)
        return try await session.respond(to: text, generating: Parts.self, options: options).content
    }

    #if DEBUG
    /// The simulators in CI have no language model. This stands in for it in the UI tests.
    private static var isFaked: Bool { ProcessInfo.processInfo.arguments.contains("-fakeLanguageModel") }
    #endif
}
