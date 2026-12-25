import AppIntents

/// Search in MailArchi, for Siri, Spotlight and the Shortcuts app. The results open in the app, behind its lock, so
/// Siri never reads anything from a mail.
@AppIntent(schema: .system.searchInApp)
struct SearchIntent: ShowInAppSearchResultsIntent {
    static let title: LocalizedStringResource = "Mails suchen"
    static let description = IntentDescription("Öffnet MailArchi mit den Treffern. Auch ganze Sätze gehen, zum Beispiel „Rechnung von Hellstrom letzten Sommer“.")
    static let searchScopes: [StringSearchScope] = [.general]

    var criteria: StringSearchCriteria

    @MainActor
    func perform() async throws -> some IntentResult {
        // Empty if the phrase or the shortcut says nothing about what to look for.
        if criteria.term.allSatisfy(\.isWhitespace) {
            Launch.shared.open(.search)
        } else {
            Launch.shared.sentence = criteria.term
        }
        return .result()
    }
}

nonisolated struct Shortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: SearchIntent(),
                    // Translated in AppShortcuts.strings.
                    phrases: ["Suche in \(.applicationName)", "Mails suchen in \(.applicationName)", "Durchsuche \(.applicationName)"],
                    shortTitle: "Mails suchen", systemImageName: "magnifyingglass")
    }
}
