import SwiftUI

/// Shows what the app can do, page by page: at the first start, and again from the settings.
struct TourView: View {
    /// Whether the tour was finished or skipped once.
    static let seenKey = "hasSeenTour"

    let onFinish: () -> Void
    @State private var page = TourPage.welcome

    private var isLast: Bool { page == TourPage.allCases.last }

    var body: some View {
        TabView(selection: $page) {
            ForEach(TourPage.allCases, id: \.self) { page in
                TourPageView(page: page).tag(page)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .safeAreaInset(edge: .top, spacing: 0) {
            Button("Überspringen", action: onFinish)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                // On the last page, the big button does the same.
                .opacity(isLast ? 0 : 1)
                .disabled(isLast)
                .accessibilityHidden(isLast)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { controls }
        .background(Color(.systemGroupedBackground))
        .sensoryFeedback(.selection, trigger: page)
    }

    private var controls: some View {
        VStack(spacing: 18) {
            HStack(spacing: 7) {
                ForEach(TourPage.allCases, id: \.self) { other in
                    Capsule()
                        .fill(other == page ? AnyShapeStyle(.tint) : AnyShapeStyle(.fill))
                        .frame(width: other == page ? 22 : 8, height: 8)
                }
            }
            .animation(.snappy, value: page)
            .accessibilityHidden(true)
            Button(action: goOn) {
                Text(isLast ? "Los geht’s" : "Weiter")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .tint(.accentFill)
        }
        .frame(maxWidth: 420)
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
    }

    private func goOn() {
        let pages = TourPage.allCases
        guard let index = pages.firstIndex(of: page), index + 1 < pages.count else { return onFinish() }
        withAnimation { page = pages[index + 1] }
    }
}

enum TourPage: CaseIterable {
    case welcome, search, sentences, reading, overview, safety

    var title: LocalizedStringKey {
        switch self {
        case .welcome: "Dein Mail-Archiv in der Tasche"
        case .search: "Schnell finden"
        case .sentences: "Einfach einen Satz schreiben"
        case .reading: "Bequem lesen"
        case .overview: "Alles im Überblick"
        case .safety: "Privat und immer dabei"
        }
    }

    var text: LocalizedStringKey {
        switch self {
        case .welcome: "MailArchi durchsucht deinen eigenen Mail-Archiver-Server, auf dem iPhone und auf dem iPad."
        case .search: "Das Suchfeld findet auch Mails, die Jahre zurückliegen."
        case .sentences: "Du musst nicht wissen, wie man Filter setzt. Das macht dein Gerät für dich."
        case .reading: "Mails sehen so aus, wie sie gedacht waren, hell und dunkel."
        case .overview: "Sieh auf einen Blick, was in deinem Archiv steckt."
        case .safety: "Dein Archiv gehört dir."
        }
    }

    var points: [Point] {
        switch self {
        case .welcome: [
            Point("eye", "Die App liest nur. Sie löscht und ändert nichts in deinem Archiv."),
            Point("square.and.arrow.up.on.square", "Zum Löschen oder Wiederherstellen öffnest du die Mail direkt im Web.")
        ]
        case .search: [
            Point("line.3.horizontal.decrease", "Kombiniere Filter für Konto, Zeitraum, Ordner und Richtung."),
            Point("arrow.up.arrow.down", "Sortiere nach Datum, Absender oder Betreff."),
            Point("sidebar.left", "Ganz links liegen deine Postfächer und Ordner. Auf dem iPhone wischst du nach rechts dorthin."),
            Point("pin", "Merke dir Suchen, die du oft brauchst. Sie stehen dann über deinen Postfächern.")
        ]
        case .sentences: [
            Point("sparkles", "Schreib ins Suchfeld, was du suchst, und tippe auf „Als Satz verstehen“."),
            Point("slider.horizontal.3", "Daraus werden Filter, die du einzeln ändern oder entfernen kannst."),
            Point("lock", "Apples Sprachmodell läuft auf deinem Gerät und sieht keine Mails."),
            Point("mic", "Sag zu Siri: „Mails suchen in MailArchi“. Dann ist das Suchfeld gleich offen.")
        ]
        case .reading: [
            Point("paperclip", "Anhänge öffnen sich direkt in der App. E-Rechnungen erscheinen als lesbares PDF."),
            Point("person.crop.circle", "Unter dem Betreff findest du alle Mails vom selben Absender oder mit demselben Betreff."),
            Point("text.magnifyingglass", "Suche in langen Mails nach einem Wort."),
            Point("printer", "Drucke eine Mail, oder teile sie als PDF.")
        ]
        case .overview: [
            Point("chart.bar", "Empfangene und gesendete Mails, nach Monaten oder Jahren."),
            Point("person.2", "Wer dir am häufigsten schreibt und ob alle Konten abgeglichen sind."),
            Point("hand.tap", "Tippe auf ein Konto oder einen Absender, um die Mails dazu zu sehen."),
            Point("widget.small", "Das Widget zeigt die wichtigsten Zahlen und führt direkt zur Suche.")
        ]
        case .safety: [
            Point("faceid", "Face ID, Touch ID oder der Gerätecode schützen dein Archiv."),
            Point("airplane", "Die 200 zuletzt geöffneten Mails bleiben ohne Internet lesbar."),
            Point("server.rack", "Es gibt keine Statistik, keine Werbung und keinen Server des Entwicklers.")
        ]
        }
    }

    struct Point: Identifiable {
        let symbol: String
        let text: LocalizedStringKey
        var id: String { symbol }

        init(_ symbol: String, _ text: LocalizedStringKey) {
            self.symbol = symbol
            self.text = text
        }
    }
}

private struct TourPageView: View {
    let page: TourPage

    var body: some View {
        ScrollView {
            VStack(spacing: 26) {
                TourPicture(page: page)
                VStack(spacing: 8) {
                    Text(page.title)
                        .font(.title.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text(page.text).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(page.points) { point in
                        row(point.symbol) { Text(point.text) }
                    }
                    if page == .sentences, let obstacle = SentenceSearch.obstacle {
                        row("info.circle") { Text(obstacle).foregroundStyle(.secondary) }
                    }
                }
            }
            .frame(maxWidth: 560)
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func row(_ symbol: String, @ViewBuilder text: () -> some View) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(minWidth: 32)
                .accessibilityHidden(true)
            text().frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
