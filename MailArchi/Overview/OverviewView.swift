import MailArchiKit
import SwiftUI

/// The archive in numbers. Everything that stands for mails leads to them.
struct OverviewView: View {
    @Environment(Archive.self) private var archive
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let onShow: (SearchRequest) -> Void

    var body: some View {
        let model = archive.overview
        ScrollView {
            VStack(spacing: 16) {
                if let explanation = model.error?.explanation {
                    Card {
                        Label { Text(explanation.title) } icon: { Image(systemName: explanation.symbol) }
                            .font(.headline)
                        Text(explanation.advice).foregroundStyle(.secondary)
                        Button("Erneut versuchen") { Task { await model.retry() } }
                            .buttonStyle(.bordered)
                        if model.error?.isConnectionProblem == true, !archive.recentMails.isEmpty {
                            Button("Zuletzt geöffnete Mails zeigen") { onShow(SearchRequest()) }
                                .fontWeight(.semibold)
                        }
                    }
                }
                if let overview = model.overview {
                    Tiles(overview: overview, onShow: onShow)
                    charts(model)
                    AccountsCard(overview: overview, onShow: onShow)
                    if let bytes = overview.stats.databaseBytes {
                        Text("Datenbank: \(bytes.formatted(.byteCount(style: .memory)))")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } else if model.isLoading {
                    Label { Text("Mails werden gezählt …") } icon: { ProgressView() }
                        .foregroundStyle(.secondary)
                        .padding(.top, 40)
                }
            }
            .padding(.horizontal)
            .padding(.bottom)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Überblick")
        .refreshable {
            await model.load(everything: true)
            await model.loadBars(everything: true)
        }
        .task { await model.load() }
    }

    /// Next to each other where there is room, as on the website.
    @ViewBuilder
    private func charts(_ model: OverviewModel) -> some View {
        let history = HistoryCard(model: model, onShow: onShow)
        let senders = SendersCard(model: model, onShow: onShow)
        let stack = VStack(spacing: 16) {
            history
            senders
        }
        if dynamicTypeSize.isAccessibilitySize {
            stack
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) {
                    history.frame(minWidth: 400, idealWidth: 400, maxWidth: .infinity)
                    senders.frame(width: 320)
                }
                .fixedSize(horizontal: false, vertical: true)
                stack
            }
        }
    }
}

/// The white box around each part.
struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) { content }
            .padding(16)
            // As high as its neighbour, if there is one.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 24))
    }
}

// MARK: - Tiles

private struct Tiles: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// Symbols differ in height, tiles shouldn't.
    @ScaledMetric(relativeTo: .subheadline) private var symbolHeight = 18
    let overview: Overview
    let onShow: (SearchRequest) -> Void

    var body: some View {
        let count = dynamicTypeSize.isAccessibilitySize ? 1 : horizontalSizeClass == .regular ? 4 : 2
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: count), spacing: 12) {
            Button { onShow(SearchRequest()) } label: {
                tile("Mails", symbol: "envelope", value: overview.stats.emails.formatted(), isLink: true) {
                    HStack(spacing: 10) {
                        direction(overview.incoming, symbol: "arrow.down.left", label: "Empfangen")
                        direction(overview.outgoing, symbol: "arrow.up.right", label: "Gesendet")
                    }
                }
            }
            .buttonStyle(.plain)
            tile("Anhänge", symbol: "paperclip", value: overview.stats.attachments.formatted()) {
                let average = Double(overview.stats.attachments) / Double(max(1, overview.stats.emails))
                Text("\(average.formatted(.number.precision(.fractionLength(1)))) pro Mail")
            }
            tile("Konten", symbol: "person.crop.circle", value: overview.accounts.count.formatted()) {
                Text("\(overview.domains) Domains")
            }
            tile("Älteste Mail", symbol: "clock.arrow.circlepath", value: overview.oldest?.shortMonth ?? "–") {
                Text(verbatim: overview.oldest?.formatted(.relative(presentation: .named)) ?? " ")
            }
        }
    }

    private func tile(_ title: LocalizedStringKey, symbol: String, value: String, isLink: Bool = false,
                      @ViewBuilder detail: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Label { Text(title).foregroundStyle(.secondary) } icon: {
                    Image(systemName: symbol).foregroundStyle(.tint).frame(height: symbolHeight)
                }
                if isLink {
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.forward").imageScale(.small).foregroundStyle(.tertiary)
                }
            }
            .font(.subheadline.weight(.semibold))
            Text(verbatim: value)
                .font(.title.bold())
            detail()
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(14)
        // A long value shrinks, its tile shouldn't.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
    }

    private func direction(_ count: Int, symbol: String, label: LocalizedStringKey) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).imageScale(.small).accessibilityLabel(label)
            Text(count, format: .number)
        }
    }
}

// MARK: - Senders

private struct SendersCard: View {
    let model: OverviewModel
    let onShow: (SearchRequest) -> Void

    var body: some View {
        Card {
            Text("Häufigste Absender").font(.headline)
            if let top = model.topSenders {
                ForEach(top.senders) { sender in
                    Button { onShow(SearchRequest(sender: sender.address)) } label: {
                        SenderRow(sender: sender, highest: top.senders[0].count)
                    }
                    .buttonStyle(.plain)
                }
                Text("Gezählt in den neuesten \(top.sample) empfangenen Mails")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else if model.isLoading {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
    }
}

private struct SenderRow: View {
    let sender: TopSenders.Sender
    let highest: Int

    var body: some View {
        HStack(spacing: 12) {
            StampView(address: sender.address, size: 34)
            VStack(spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(sender.address)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(sender.count, format: .number)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline)
                ProgressView(value: Double(sender.count), total: Double(highest))
                    .tint(.chartIncoming)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(.rect)
    }
}

// MARK: - Accounts

private struct AccountsCard: View {
    @Environment(Archive.self) private var archive
    let overview: Overview
    let onShow: (SearchRequest) -> Void

    var body: some View {
        Card {
            Text("Konten").font(.headline)
            ForEach(overview.accounts) { entry in
                Button { onShow(SearchRequest(accountId: entry.account.id)) } label: { AccountRow(entry: entry) }
                    .buttonStyle(.plain)
                    .contextMenu {
                        if let address = archive.address {
                            Link(destination: address.webPage(ofAccount: entry.account.id)) {
                                Label("Im Web öffnen", systemImage: "safari")
                            }
                        }
                    }
                if entry.id != overview.accounts.last?.id { Divider() }
            }
            // The API only reads, so the browser has to do it. The demo has no server to go to.
            if let address = archive.address {
                Divider()
                Link(destination: address.newAccountPage) { Label("Konto hinzufügen", systemImage: "plus") }
                    .fontWeight(.semibold)
            }
        }
    }
}

private struct AccountRow: View {
    let entry: Overview.AccountCount

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.account.name).font(.body.weight(.semibold))
                Text(entry.account.emailAddress)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(entry.count, format: .number).monospacedDigit()
                HStack(spacing: 4) {
                    if entry.account.isLate() {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .accessibilityLabel("Abgleich überfällig")
                    }
                    if let synced = entry.account.lastSynced {
                        Text("Stand \(synced.formatted(.relative(presentation: .named)))")
                    } else {
                        Text("Noch nie abgeglichen")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
