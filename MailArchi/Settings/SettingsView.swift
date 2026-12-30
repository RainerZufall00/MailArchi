import MailArchiKit
import StoreKit
import SwiftUI

extension View {
    func settingsButton() -> some View {
        modifier(SettingsButton())
    }
}

private struct SettingsButton: ViewModifier {
    @State private var isPresented = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Einstellungen", systemImage: "gearshape") { isPresented = true }
                }
            }
            .sheet(isPresented: $isPresented) { SettingsView() }
    }
}

private struct SettingsView: View {
    @Environment(Session.self) private var session
    @Environment(Archive.self) private var archive
    @Environment(AppLock.self) private var lock
    @Environment(\.dismiss) private var dismiss
    @State private var storedBytes = 0
    @State private var asksForSignOut = false
    @State private var isTestVersion = false
    @State private var showsTour = false

    var body: some View {
        NavigationStack {
            Form {
                server
                if let address = archive.address { accounts(on: address) }
                if !archive.isDemo { protection }
                storage
                sentenceSearch
                about
            }
            .navigationTitle("Einstellungen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig", role: .close) { dismiss() }
                }
            }
            .task {
                storedBytes = await archive.store.size()
                isTestVersion = await Self.isTestVersion()
            }
        }
    }

    private var server: some View {
        Section("Server") {
            if let address = archive.address {
                LabeledContent("Adresse", value: address.url.absoluteString)
            } else {
                Text("Du siehst erfundene Beispielmails. Für dein eigenes Archiv verbinde die App mit deinem Server.")
            }
            Button(archive.isDemo ? "Demo beenden" : "Abmelden", role: archive.isDemo ? nil : .destructive) {
                if archive.isDemo { signOut() } else { asksForSignOut = true }
            }
            .confirmationDialog("Vom Server abmelden?", isPresented: $asksForSignOut, titleVisibility: .visible) {
                Button("Abmelden", role: .destructive, action: signOut)
            } message: {
                Text("Der API-Schlüssel und alle gespeicherten Mails werden von diesem Gerät gelöscht. Auf dem Server ändert sich nichts.")
            }
        }
    }

    /// The API only reads, so accounts are managed in the browser.
    private func accounts(on address: ServerAddress) -> some View {
        Section {
            Link(destination: address.newAccountPage) { Label("Konto hinzufügen", systemImage: "plus") }
            Link(destination: address.accountsPage) { Label("Konten verwalten", systemImage: "safari") }
        } header: {
            Text("Konten")
        } footer: {
            Text("Öffnet Mail-Archiver im Browser. Dein Nutzer muss dort Konten verwalten dürfen. Gehört der API-Schlüssel einem anderen Nutzer, weise ihm das neue Konto zu, sonst fehlt es in der App.")
        }
    }

    private var protection: some View {
        Section {
            Toggle("App sperren", isOn: Binding { lock.isEnabled } set: { lock.isEnabled = $0 })
        } footer: {
            Text("Beim Öffnen fragt die App nach Face ID, Touch ID oder dem Gerätecode.")
        }
    }

    private var storage: some View {
        Section {
            LabeledContent("Belegt", value: storedBytes.formatted(.byteCount(style: .file)))
            Button("Gespeicherte Mails löschen", role: .destructive) {
                Task {
                    await archive.clearStore()
                    storedBytes = await archive.store.size()
                }
            }
            .disabled(storedBytes == 0)
        } header: {
            Text("Offline-Speicher")
        } footer: {
            Text("Die 200 zuletzt geöffneten Mails bleiben ohne Internet lesbar. Sie liegen verschlüsselt nur auf diesem Gerät, nicht im iCloud-Backup.")
        }
    }

    private var sentenceSearch: some View {
        Section("Suche in Alltagssprache") {
            if let obstacle = SentenceSearch.obstacle {
                Label { Text(obstacle) } icon: { Image(systemName: "sparkles").foregroundStyle(.secondary) }
            } else {
                Label {
                    Text("Bereit. Schreib einen Satz ins Suchfeld und tippe auf „Als Satz verstehen“.")
                } icon: {
                    Image(systemName: "sparkles").foregroundStyle(.tint)
                }
                if isTestVersion {
                    NavigationLink("Satzsuche testen") { SentenceTestView() }
                }
            }
        }
    }

    private var about: some View {
        Section {
            Button("Funktionen ansehen") { showsTour = true }
                .sheet(isPresented: $showsTour) { TourView { showsTour = false } }
            NavigationLink("Datenschutz") { PrivacyView() }
            if let project = URL(string: "https://github.com/RainerZufall00/MailArchi") {
                Link("Quellcode und Feedback auf GitHub", destination: project)
            }
            LabeledContent("Version", value: Self.version)
        } footer: {
            Text("MailArchi ist ein inoffizieller Client für Mail-Archiver und gehört nicht zu dessen Projekt.")
        }
    }

    private func signOut() {
        dismiss()
        Task { await session.signOut() }
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] ?? "") (\(info?["CFBundleVersion"] ?? ""))"
    }

    /// True in TestFlight and in builds from Xcode.
    private static func isTestVersion() async -> Bool {
        guard case .verified(let transaction)? = try? await AppTransaction.shared else { return false }
        return transaction.environment != .production
    }
}

private struct PrivacyView: View {
    var body: some View {
        List {
            Section("Was die App sendet") {
                Text("Die App spricht nur mit deinem eigenen Server. Es gibt keine Statistik, keine Werbung und keinen Server des Entwicklers.")
            }
            Section("Bilder in Mails") {
                Text("Viele Mails enthalten nur Links zu Bildern. Beim Öffnen lädt die App sie vom Server des Absenders. Er kann daran sehen, wann und von welcher IP-Adresse du die Mail geöffnet hast.")
            }
            Section("Was auf dem Gerät liegt") {
                Text("API-Schlüssel und zusätzliche Anmeldung liegen im Schlüsselbund. Zuletzt geöffnete Mails, deine Suchen und die Zahlen im Überblick liegen verschlüsselt in der App. Beim Abmelden wird alles gelöscht.")
            }
            Section("Widget und Siri") {
                Text("Das Widget zeigt nur, wie viele Mails und Anhänge im Archiv sind, auch ohne Face ID. Siri gibt der App deinen Suchtext und bekommt keine Mails.")
            }
            Section("Suche in Alltagssprache") {
                Text("Apples Sprachmodell läuft auf deinem Gerät und sieht keine Mails.")
            }
        }
        .navigationTitle("Datenschutz")
        .navigationBarTitleDisplayMode(.inline)
    }
}
