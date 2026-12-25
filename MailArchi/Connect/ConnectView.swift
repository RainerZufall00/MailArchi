import MailArchiKit
import SwiftUI

/// The first screen: address and key of the server, or a look around with invented mails.
struct ConnectView: View {
    private enum Field { case address, key }

    @Environment(Session.self) private var session
    @Environment(AppLock.self) private var lock
    @State private var address = ""
    @State private var key = ""
    /// Starts with what Cloudflare Access wants, the most common of these services.
    @State private var headers = [HeaderFields(name: "CF-Access-Client-Id"), HeaderFields(name: "CF-Access-Client-Secret")]
    @State private var problem: Session.ConnectionProblem?
    @State private var isConnecting = false
    @FocusState private var focus: Field?

    var body: some View {
        Form {
            Section {
                VStack(spacing: 14) {
                    Image(.logo)
                        .resizable()
                        .frame(width: 96, height: 96)
                        .clipShape(.rect(cornerRadius: 22, style: .continuous))
                        .accessibilityHidden(true)
                    Text("Dein Mail-Archiv in der Tasche")
                        .font(.title.bold())
                    Text("MailArchi durchsucht deinen eigenen Mail-Archiver-Server. Die App liest nur, sie löscht und ändert nichts.")
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                // The form would rather cut the title off than wrap it.
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }

            Section {
                TextField("Adresse, zum Beispiel archiv.example.org", text: $address)
                    .textContentType(.URL)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focus, equals: .address)
                    .submitLabel(.next)
                    .onSubmit { focus = .key }
                SecureField("API-Schlüssel", text: $key)
                    .textContentType(.password)
                    .focused($focus, equals: .key)
                    .submitLabel(.go)
                    .onSubmit(connect)
            } footer: {
                if isUnencrypted {
                    Label("Diese Verbindung ist unverschlüsselt. Im eigenen Netz ist das in Ordnung, solange du allen darin vertraust.",
                          systemImage: "lock.open")
                }
            }

            Section {
                DisclosureGroup("Zusätzliche Anmeldung vor dem Server") { extraLogin }
            }

            if let problem {
                Section {
                    Label {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(problem.explanation.title).font(.headline)
                            Text(problem.explanation.advice).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: problem.explanation.symbol).foregroundStyle(.orange)
                    }
                }
            }

            Section {
                Button(action: connect) {
                    HStack(spacing: 10) {
                        if isConnecting { ProgressView().tint(.white) }
                        Text("Verbinden")
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(address.isEmpty || key.isEmpty || isConnecting)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            Section {
                DisclosureGroup("Woher bekomme ich einen API-Schlüssel?") { KeyInstructions() }
                Button("Mit Beispielmails ausprobieren", systemImage: "eye") { session.openDemo() }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .frame(maxWidth: 620)
        .frame(maxWidth: .infinity)
        // Also below the keyboard, which is translucent.
        .background { Color(.systemGroupedBackground).ignoresSafeArea() }
        .onChange(of: [address, key]) { problem = nil }
        .onChange(of: headers) { problem = nil }
    }

    @ViewBuilder
    private var extraLogin: some View {
        Text("Nur nötig, wenn ein Dienst wie Cloudflare Access vor deinem Server eine eigene Anmeldung verlangt. Die App schickt diese Kopfzeilen bei jeder Anfrage mit.")
            .font(.subheadline)
            .foregroundStyle(.secondary)
        ForEach($headers) { $header in
            VStack(alignment: .leading, spacing: 6) {
                TextField("Name der Kopfzeile", text: $header.name)
                    .font(.footnote.monospaced())
                    .foregroundStyle(.secondary)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                SecureField("Wert", text: $header.value)
            }
        }
        Button("Weitere Kopfzeile", systemImage: "plus") { headers.append(HeaderFields()) }
    }

    private var isUnencrypted: Bool {
        (try? ServerAddress(address))?.isEncrypted == false
    }

    /// Those with a value.
    private func extraHeaders() throws(Session.ConnectionProblem) -> [ExtraHeader] {
        var result: [ExtraHeader] = []
        for header in headers where !header.value.isEmpty {
            guard let valid = ExtraHeader(name: header.name, value: header.value) else { throw .header(header.name) }
            result.append(valid)
        }
        return result
    }

    private func connect() {
        guard !address.isEmpty, !key.isEmpty, !isConnecting else { return }
        focus = nil
        isConnecting = true
        lock.skip()
        Task {
            defer { isConnecting = false }
            do throws(Session.ConnectionProblem) {
                try await session.connect(to: address, login: Login(key: key, headers: try extraHeaders()))
            } catch {
                let problem = error
                withAnimation { self.problem = problem }
            }
        }
    }
}

private nonisolated struct HeaderFields: Identifiable, Equatable {
    let id = UUID()
    var name = ""
    var value = ""
}

private struct KeyInstructions: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("1. Setze auf dem Server **Api__Enabled=true** und starte Mail-Archiver neu.")
            Text("2. Lege einen eigenen Nutzer ohne Admin-Rechte an und weise ihm die Postfächer zu.")
            Text("3. Melde dich als dieser Nutzer an und erstelle im Menü unter seinem Namen einen API-Schlüssel.")
            if let guide = URL(string: "https://github.com/s1t5/mail-archiver/blob/main/doc/API.md") {
                Link("Anleitung von Mail-Archiver", destination: guide)
            }
        }
        .font(.subheadline)
        .padding(.vertical, 4)
    }
}
