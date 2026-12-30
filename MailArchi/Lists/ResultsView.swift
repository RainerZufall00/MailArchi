import MailArchiKit
import SwiftUI

/// The mails a search finds, with its filters on top. An empty search shows the newest mails.
struct ResultsView: View {
    @Environment(Archive.self) private var archive
    @Binding var request: SearchRequest
    /// Set where the mail opens in another column instead of on top.
    var selection: Binding<OpenMail?>?

    @State private var list: MailList?
    @State private var sharedFile: SharedFile?
    @State private var problem: Explanation?

    var body: some View {
        List(selection: selection) {
            FilterBar(request: $request)
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .selectionDisabled()
            if let list {
                content(of: list)
            }
        }
        .listStyle(.plain)
        .navigationTitle(title)
        .navigationSubtitle(subtitle)
        .refreshable { await reload() }
        .task(id: request) {
            if list?.request != request { list = archive.list(for: request) }
            // The archive loads the newest mails itself, together with what is stored.
            if list !== archive.newest { await list?.loadIfNeeded() }
        }
        .toolbar {
            // The others are always within reach.
            if !isNewest, folderName == nil {
                ToolbarItem(placement: .topBarTrailing) { pinButton }
            }
        }
        .sheet(item: $sharedFile) { ShareSheet(file: $0) }
        .problemAlert($problem)
    }

    private var pinButton: some View {
        let isPinned = archive.pinnedSearches.contains(request)
        return Button(isPinned ? "Suche nicht mehr merken" : "Suche merken", systemImage: isPinned ? "pin.fill" : "pin") {
            archive.pin(request, !isPinned)
        }
        .contentTransition(.symbolEffect(.replace))
        .sensoryFeedback(.success, trigger: isPinned) { _, isPinned in isPinned }
    }

    // MARK: Title

    private var isNewest: Bool { request == SearchRequest() }

    /// The folder's name, if the request shows a folder and nothing else filters it.
    private var folderName: String? {
        guard let folder = request.folder,
              request == SearchRequest(accountId: request.accountId, folder: folder, order: request.order) else { return nil }
        return folder.split(separator: "/").last.map { FolderName.display(String($0)) }
    }

    private var title: Text {
        if isNewest { return Text("Neueste Mails") }
        if let folderName { return Text(folderName) }
        guard let list, list.phase == .ready, list.total > 0 else { return Text("Suche") }
        return Text("\(list.total) Treffer")
    }

    private var subtitle: Text {
        guard folderName != nil, let list, list.phase == .ready else { return Text(verbatim: "") }
        return Text("\(list.total) Mails")
    }

    // MARK: Content

    @ViewBuilder
    private func content(of list: MailList) -> some View {
        if case .failed(let error) = list.phase, !list.isAtEnd {
            ProblemRow(explanation: error.explanation) { await reload() }
        }
        if isNewest, case .failed(let error) = list.phase, error.isConnectionProblem, !list.isAtEnd, !archive.recentMails.isEmpty {
            Section("Zuletzt geöffnet") {
                ForEach(archive.recentMails) { row(for: $0, in: list, hasDateAbove: false) }
            }
        } else if list.mails.isEmpty {
            switch list.phase {
            case .loading: placeholders
            case .ready: NoResults(request: $request).listRowSeparator(.hidden)
            case .failed: EmptyView()
            }
        } else {
            OtherSearchButton(request: $request)
                .font(.subheadline)
                .listRowSeparator(.hidden)
                .selectionDisabled()
            if list.request.isSortedByDate {
                ForEach(list.mails.sections()) { section in
                    Section { rows(for: section.mails, in: list) } header: { section.title.text }
                }
            } else {
                Section { rows(for: list.mails, in: list, haveDateAbove: false) }
            }
            if list.isAtEnd {
                switch list.phase {
                case .loading: ProgressView().frame(maxWidth: .infinity).listRowSeparator(.hidden)
                case .failed(let error): ProblemRow(explanation: error.explanation) { await list.loadNextPage() }
                case .ready: EmptyView()
                }
            }
        }
    }

    private func rows(for mails: [MailSummary], in list: MailList, haveDateAbove: Bool = true) -> some View {
        ForEach(mails) { mail in
            row(for: mail, in: list, hasDateAbove: haveDateAbove)
                // A task of its own, because `task` would be cancelled when the row scrolls away.
                .onAppear { Task { await list.loadMore(after: mail) } }
        }
    }

    private func row(for mail: MailSummary, in list: MailList, hasDateAbove: Bool) -> some View {
        let isSelected = selection?.wrappedValue?.mail.id == mail.id
        return NavigationLink(value: OpenMail(mail: mail, list: list)) {
            MailRow(mail: mail, hasDateAbove: hasDateAbove)
                // Not the white that lists use on their own, strong selection.
                .foregroundStyle(Color(.label), Color(.secondaryLabel))
        }
        .navigationLinkIndicatorVisibility(.hidden)
        // The system fills the whole row, and its colour shines through the glass of the sidebar next to it.
        .listRowBackground(isSelected ? RoundedRectangle(cornerRadius: 16).fill(Color.accentSoft).padding(.horizontal, 8) : nil)
        .contextMenu {
            Menu("Teilen", systemImage: "square.and.arrow.up") {
                ExportButtons { export(mail, as: $0) }
            }
            if let address = archive.address {
                Link(destination: address.webPage(ofMail: mail.id)) { Label("Im Web öffnen", systemImage: "safari") }
            }
        }
    }

    private var placeholders: some View {
        ForEach(0..<8, id: \.self) { index in
            MailRow(mail: MailSummary(id: index, accountId: 0, subject: "Betreff einer Mail", from: "name@example.org", to: "",
                                      sentDate: .now(), folderName: ""))
                .redacted(reason: .placeholder)
        }
        .accessibilityHidden(true)
    }

    // MARK: Actions

    private func reload() async {
        if isNewest { await archive.refresh() } else { await list?.reload() }
    }

    private func export(_ mail: MailSummary, as export: MailExport) {
        Task {
            let model = MailModel(id: mail.id, api: archive.api, store: archive.store)
            await model.load()
            do throws(ArchiveError) {
                sharedFile = try await export.start(with: model)
            } catch {
                problem = error.explanation
            }
        }
    }
}

// MARK: - Rows

struct MailRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let mail: MailSummary
    /// Whether a section header says the month.
    var hasDateAbove = true

    var body: some View {
        // With very large type, a date next to the subject would leave no room for it.
        let isLarge = dynamicTypeSize.isAccessibilitySize
        HStack(spacing: 12) {
            StampView(address: mail.correspondent)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(mail.displaySubject)
                        .font(.body.weight(.semibold))
                        .lineLimit(isLarge ? 3 : 1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if !isLarge { date }
                }
                HStack(spacing: 4) {
                    if mail.isOutgoing {
                        Image(systemName: "arrow.up.right").imageScale(.small).accessibilityLabel("Gesendet an")
                    }
                    Text(mail.correspondent)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if mail.hasAttachments {
                        Image(systemName: "paperclip").imageScale(.small).accessibilityLabel("Mit Anhang")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                if isLarge { date }
            }
            // Otherwise the line starts at the first text, which is the one on the stamp.
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }

    private var date: some View {
        Text(hasDateAbove ? mail.sentDate.short() : mail.sentDate.numeric)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .monospacedDigit()
    }
}

/// An error above a list that may still show older mails, or at its end.
private struct ProblemRow: View {
    let explanation: Explanation
    let retry: () async -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label { Text(explanation.title) } icon: { Image(systemName: explanation.symbol) }
                .font(.headline)
            Text(explanation.advice)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button("Erneut versuchen") { Task { await retry() } }
                .buttonStyle(.bordered)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 22))
        .listRowSeparator(.hidden)
        .selectionDisabled()
    }
}

private struct NoResults: View {
    @Binding var request: SearchRequest

    var body: some View {
        ContentUnavailableView {
            Label("Keine Treffer", systemImage: "magnifyingglass")
        } description: {
            if request.sender != nil {
                Text("Der Server kennt nur die Adressen der Absender, nicht ihre Namen.")
            } else if request.text.split(separator: " ").count > 1 {
                Text("Alle Wörter müssen in der Mail vorkommen. Versuch es mit weniger.")
            } else {
                Text("Hier ist keine Mail, die zu deinen Filtern passt.")
            }
        } actions: {
            OtherSearchButton(request: $request).buttonStyle(.bordered)
        }
    }
}

/// Senders and words are different searches on the server, see `withSenderAsWord`. This leads from one to the other.
private struct OtherSearchButton: View {
    @Binding var request: SearchRequest

    var body: some View {
        // A whole address, as in the overview, leaves nothing to look for elsewhere.
        if let sender = request.sender, !sender.contains("@"), let other = request.withSenderAsWord {
            Button("„\(sender)“ im Text suchen", systemImage: "text.magnifyingglass") { request = other }
        } else if let other = request.withWordAsSender, let sender = other.sender {
            Button("„\(sender)“ als Absender suchen", systemImage: "person.crop.circle") { request = other }
        }
    }
}
