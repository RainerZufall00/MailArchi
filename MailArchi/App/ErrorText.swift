import MailArchiKit
import SwiftUI

/// What went wrong, and what the user can do about it.
nonisolated struct Explanation: Hashable {
    var title: LocalizedStringResource
    var advice: LocalizedStringResource
    var symbol = "exclamationmark.triangle"

    // `LocalizedStringResource` isn't hashable everywhere, its key is enough here.
    static func == (left: Explanation, right: Explanation) -> Bool { left.title.key == right.title.key }
    func hash(into hasher: inout Hasher) { hasher.combine(title.key) }
}

extension ArchiveError {
    var explanation: Explanation {
        switch self {
        case .keyRejected:
            Explanation(title: "Der Server lehnt den API-Schlüssel ab",
                        advice: "Vielleicht ist der Schlüssel abgelaufen oder wurde gelöscht. Erstelle in Mail-Archiver einen neuen und melde dich damit an.",
                        symbol: "key.slash")
        case .apiDisabled:
            Explanation(title: "Die API ist ausgeschaltet",
                        advice: "Setze auf dem Server die Einstellung Api__Enabled=true und starte Mail-Archiver neu.",
                        symbol: "powerplug")
        case .mailGone:
            Explanation(title: "Diese Mail gibt es nicht mehr",
                        advice: "Sie wurde gelöscht, oder du darfst sie nicht mehr sehen.",
                        symbol: "envelope.badge.shield.half.filled")
        case .downloadsDisabled:
            Explanation(title: "Der Server gibt keine Dateien heraus",
                        advice: "Downloads sind auf diesem Server gesperrt. Ändern kann das nur, wer Mail-Archiver verwaltet.",
                        symbol: "arrow.down.circle.dotted")
        case .tooManyRequests(let seconds):
            Explanation(title: "Zu viele Anfragen",
                        advice: "Der Server bittet um eine Pause. Versuch es in \(seconds) Sekunden noch einmal.",
                        symbol: "hourglass")
        case .notTheArchive:
            Explanation(title: "Dort antwortet kein Mail-Archiver",
                        advice: "Unter der Adresse kommt eine andere Seite. Ist es eine Anmeldung vor dem Server, nimm den Pfad /api davon aus oder trage ihre Zugangsdaten beim Verbinden mit ein.",
                        symbol: "questionmark.app")
        case .serverFailed(let status):
            Explanation(title: "Der Server meldet einen Fehler",
                        advice: "Fehler \(status). Näheres steht im Protokoll von Mail-Archiver.",
                        symbol: "server.rack")
        case .unreachable:
            Explanation(title: "Server nicht erreichbar",
                        advice: "Prüfe die Internetverbindung. Steht der Server zu Hause, brauchst du unterwegs dein VPN.",
                        symbol: "wifi.slash")
        case .timedOut:
            Explanation(title: "Der Server antwortet nicht rechtzeitig",
                        advice: "Vielleicht ist er gerade ausgelastet. Steht er zu Hause, brauchst du unterwegs dein VPN.",
                        symbol: "clock.badge.exclamationmark")
        case .insecureConnection:
            Explanation(title: "Keine sichere Verbindung",
                        advice: "iOS vertraut dem Zertifikat nicht oder verlangt HTTPS. Im lokalen Netz hilft oft die IP-Adresse statt des Namens.",
                        symbol: "lock.slash")
        case .storageFull:
            Explanation(title: "Die Datei ließ sich nicht speichern",
                        advice: "Vermutlich ist auf dem Gerät kein Platz mehr frei.",
                        symbol: "internaldrive")
        }
    }
}

extension Session.ConnectionProblem {
    var explanation: Explanation {
        switch self {
        case .address(.invalid):
            Explanation(title: "Das ist keine gültige Adresse",
                        advice: "Gib die Adresse so ein wie im Browser, zum Beispiel archiv.example.org.",
                        symbol: "link")
        case .address(.needsHTTPS):
            Explanation(title: "Diese Adresse braucht HTTPS",
                        advice: "Ohne Verschlüsselung könnte unterwegs jeder deinen Schlüssel und deine Mails mitlesen. HTTP geht nur im lokalen Netz.",
                        symbol: "lock.slash")
        case .header(let name):
            Explanation(title: "Die Kopfzeile „\(name)“ lässt sich nicht senden",
                        advice: "Prüfe Name und Wert der zusätzlichen Anmeldung. „Authorization“ geht nicht, darin schickt die App den API-Schlüssel.",
                        symbol: "text.badge.xmark")
        case .archive(let error):
            error.explanation
        case .noAccounts:
            Explanation(title: "Der Schlüssel funktioniert, aber es gibt kein Postfach",
                        advice: "Weise dem Nutzer, dem der Schlüssel gehört, in Mail-Archiver mindestens ein Postfach zu.",
                        symbol: "tray")
        case .keychain:
            Explanation(title: "Der Schlüssel ließ sich nicht speichern",
                        advice: "Der Schlüsselbund von iOS hat ihn abgelehnt. Starte das Gerät neu und versuch es noch einmal.",
                        symbol: "key.slash")
        }
    }
}

/// Fills a screen that has nothing else to show.
struct ProblemView: View {
    let explanation: Explanation
    var retry: (() async -> Void)?
    @State private var isRetrying = false

    var body: some View {
        ContentUnavailableView {
            Label { Text(explanation.title) } icon: { Image(systemName: explanation.symbol) }
        } description: {
            Text(explanation.advice)
        } actions: {
            if let retry {
                Button("Erneut versuchen") {
                    isRetrying = true
                    Task {
                        await retry()
                        isRetrying = false
                    }
                }
                .buttonStyle(.bordered)
                .disabled(isRetrying)
                // It can take half a minute until the server is given up again.
                if isRetrying { ProgressView() }
            }
        }
    }
}

extension View {
    func problemAlert(_ explanation: Binding<Explanation?>) -> some View {
        alert(explanation.wrappedValue.map { Text($0.title) } ?? Text(verbatim: ""),
              isPresented: Binding { explanation.wrappedValue != nil } set: { if !$0 { explanation.wrappedValue = nil } },
              presenting: explanation.wrappedValue) { _ in
        } message: { explanation in
            Text(explanation.advice)
        }
    }
}
