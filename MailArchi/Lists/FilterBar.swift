import MailArchiKit
import SwiftUI

/// Everything a search consists of, each part on its own and removable.
struct FilterBar: View {
    private enum Filter: CaseIterable {
        case account, period, folder, direction, order
    }

    private enum Sheet: Identifiable {
        case period, folder
        var id: Self { self }
    }

    @Environment(Archive.self) private var archive
    @Binding var request: SearchRequest
    @State private var sheet: Sheet?
    @State private var position = ScrollPosition(edge: .leading)

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                if !request.text.isEmpty {
                    Chip(Text(request.text), symbol: "text.magnifyingglass") { change { $0.text = "" } }
                }
                if let sender = request.sender {
                    Chip(Text(sender), symbol: "person") { change { $0.sender = nil } }
                }
                if let subject = request.subject {
                    Chip(Text(subject), symbol: "text.bubble") { change { $0.subject = nil } }
                }
                // Active ones first, so they are visible without scrolling.
                ForEach(filters.filter(isActive), id: \.self, content: chip)
                ForEach(filters.filter { !isActive($0) }, id: \.self, content: chip)
            }
            .padding(.horizontal)
            .padding(.vertical, 6)
        }
        .scrollIndicators(.hidden)
        .scrollPosition($position)
        // A new filter moves to the front, maybe out of sight.
        .onChange(of: request) { withAnimation { position.scrollTo(edge: .leading) } }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .period: PeriodPicker(period: request.period) { period in change { $0.period = period } }
            case .folder: FolderPicker { folder in
                change {
                    $0.accountId = folder.accountId
                    $0.folder = folder.folder
                }
            }
            }
        }
    }

    /// On the start screen, every assignment to the request opens a new screen. So several changes need to be one.
    private func change(_ edit: (inout SearchRequest) -> Void) {
        var new = request
        edit(&new)
        request = new
    }

    private var filters: [Filter] {
        Filter.allCases.filter { $0 != .account || archive.accounts.count > 1 || request.accountId != nil }
    }

    private func isActive(_ filter: Filter) -> Bool {
        switch filter {
        case .account: request.accountId != nil
        case .period: request.period != nil
        case .folder: request.folder != nil
        case .direction: request.direction != nil
        case .order: request.order != nil
        }
    }

    @ViewBuilder
    private func chip(for filter: Filter) -> some View {
        switch filter {
        case .account:
            let account = archive.accounts.first { $0.id == request.accountId }
            Chip(account.map { Text($0.name) } ?? Text("Konto"), symbol: "person.crop.circle",
                 // A folder belongs to its account, so it goes with it.
                 remove: request.accountId == nil ? nil : { change { $0.accountId = nil; $0.folder = nil } }) {
                ForEach(archive.accounts) { account in
                    Button(account.name) {
                        change {
                            if account.id != $0.accountId { $0.folder = nil }
                            $0.accountId = account.id
                        }
                    }
                }
            }
        case .period:
            let now = MailDate.now().date
            let lastYear = MailDate.calendar.date(byAdding: .year, value: -1, to: now) ?? now
            Chip(request.period.map { Text($0.label) } ?? Text("Zeitraum"), symbol: "calendar",
                 remove: request.period == nil ? nil : { change { $0.period = nil } }) {
                Button("Diesen Monat") { change { $0.period = Period(.month, around: now) } }
                Button("Dieses Jahr") { change { $0.period = Period(.year, around: now) } }
                Button("Letztes Jahr") { change { $0.period = Period(.year, around: lastYear) } }
                Divider()
                Button("Zeitraum wählen …") { sheet = .period }
            }
        case .folder:
            Chip(request.folder.map { Text(FolderName.display($0)) } ?? Text("Ordner"), symbol: "folder",
                 action: { sheet = .folder }, remove: request.folder == nil ? nil : { change { $0.folder = nil } })
        case .direction:
            Chip(request.direction.map { Text($0.label) } ?? Text("Richtung"), symbol: "arrow.left.arrow.right",
                 remove: request.direction == nil ? nil : { change { $0.direction = nil } }) {
                Button("Empfangen") { change { $0.direction = .incoming } }
                Button("Gesendet") { change { $0.direction = .outgoing } }
            }
        case .order:
            Chip(request.order.map { Text($0.label) } ?? Text("Sortierung"), symbol: "arrow.up.arrow.down",
                 remove: request.order == nil ? nil : { change { $0.order = nil } }) {
                ForEach(MailOrder.allCases, id: \.self) { order in
                    Button(order.label) { change { $0.order = order } }
                }
            }
        }
    }
}

/// A capsule that shows one filter: grey while unused, coloured and removable once it is set.
private struct Chip<Items: View>: View {
    let label: Text
    let symbol: String
    var remove: (() -> Void)?
    var action: (() -> Void)?
    @ViewBuilder var items: Items

    var body: some View {
        HStack(spacing: 0) {
            if let action {
                Button(action: action) { content }
            } else if Items.self == EmptyView.self {
                content
            } else {
                Menu { items } label: { content }
            }
            if let remove {
                Button(action: remove) {
                    Image(systemName: "xmark")
                        .font(.footnote.weight(.bold))
                        .frame(width: 34)
                        .frame(maxHeight: .infinity)
                        .contentShape(.rect)
                }
                .accessibilityLabel("\(label) entfernen")
            }
        }
        .font(.subheadline.weight(remove == nil ? .medium : .semibold))
        .foregroundStyle(remove == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(.tint))
        .frame(minHeight: 38)
        .background(remove == nil ? AnyShapeStyle(.fill.tertiary) : AnyShapeStyle(Color.accentSoft), in: .capsule)
        // Without this, a tap anywhere in the row of the list would press every button in it.
        .buttonStyle(.plain)
    }

    private var content: some View {
        HStack(spacing: 6) {
            if remove != nil { Image(systemName: symbol).imageScale(.small) }
            label.lineLimit(1)
            if remove == nil { Image(systemName: "chevron.down").font(.caption2.weight(.bold)).foregroundStyle(.secondary) }
        }
        .padding(.leading, 13)
        .padding(.trailing, remove == nil ? 11 : 0)
        .frame(maxHeight: .infinity)
        .contentShape(.rect)
    }
}

extension Chip {
    init(_ label: Text, symbol: String, remove: (() -> Void)?, @ViewBuilder items: () -> Items) {
        self.init(label: label, symbol: symbol, remove: remove, action: nil, items: items)
    }
}

extension Chip where Items == EmptyView {
    init(_ label: Text, symbol: String, remove: @escaping () -> Void) {
        self.init(label: label, symbol: symbol, remove: remove, action: nil) { EmptyView() }
    }

    init(_ label: Text, symbol: String, action: @escaping () -> Void, remove: (() -> Void)?) {
        self.init(label: label, symbol: symbol, remove: remove, action: action) { EmptyView() }
    }
}

// MARK: - Pickers

private struct PeriodPicker: View {
    @Environment(\.dismiss) private var dismiss
    let onPick: (Period) -> Void
    @State private var start: Date
    @State private var end: Date

    init(period: Period?, onPick: @escaping (Period) -> Void) {
        let now = MailDate.now().date
        self.onPick = onPick
        _start = State(initialValue: period?.start ?? MailDate.calendar.date(byAdding: .month, value: -1, to: now) ?? now)
        _end = State(initialValue: period?.end ?? now)
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Von", selection: $start, displayedComponents: .date)
                DatePicker("Bis", selection: $end, displayedComponents: .date)
            }
            // The dates are wall clock days read as GMT, see `MailDate`.
            .environment(\.timeZone, .gmt)
            .environment(\.calendar, MailDate.calendar)
            .navigationTitle("Zeitraum")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Übernehmen") {
                        onPick(Period(start: start, end: end))
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

private struct FolderPicker: View {
    @Environment(Archive.self) private var archive
    @Environment(\.dismiss) private var dismiss
    let onPick: (SearchRequest) -> Void
    @State private var picked: SearchRequest?

    var body: some View {
        NavigationStack {
            List(selection: $picked) {
                MailboxSections { folder, label in label.tag(folder) }
            }
            .onChange(of: picked) { _, picked in
                guard let picked else { return }
                onPick(picked)
                dismiss()
            }
            .task { await archive.loadFolders() }
            .navigationTitle("Ordner")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen", role: .cancel) { dismiss() }
                }
            }
        }
    }
}
