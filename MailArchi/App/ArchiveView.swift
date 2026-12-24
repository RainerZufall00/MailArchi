import MailArchiKit
import SwiftUI

/// The main screen: tabs on the iPhone, three columns where there is room for them.
struct ArchiveView: View {
    @Environment(Archive.self) private var archive
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                ColumnsView()
            } else {
                TabsView()
            }
        }
        .task { await archive.start() }
        .onChange(of: scenePhase) {
            if scenePhase == .active { Task { await archive.refreshAfterBreak() } }
        }
    }
}

/// A mail together with the list it was opened from, so the reader can step through that list.
nonisolated struct OpenMail: Hashable {
    let mail: MailSummary
    let list: MailList

    static func == (left: OpenMail, right: OpenMail) -> Bool {
        left.mail.id == right.mail.id && left.list === right.list
    }

    func hash(into hasher: inout Hasher) { hasher.combine(mail.id) }
}

// MARK: - iPhone

private struct TabsView: View {
    var body: some View {
        TabView {
            Tab("Archiv", systemImage: "archivebox") {
                SearchStack { show in
                    // The start screen always shows the newest mails. Searches and filters open on top of it.
                    ResultsView(request: Binding { SearchRequest() } set: { show($0) })
                        .safeAreaBar(edge: .bottom) {
                            SearchFieldButton { withoutAnimation { show(SearchRequest()) } }
                        }
                        .settingsButton()
                }
            }
            Tab("Ordner", systemImage: "folder") {
                SearchStack { _ in FoldersView() }
            }
            Tab("Überblick", systemImage: "chart.bar") {
                SearchStack { show in OverviewView(onShow: show) }
            }
        }
    }
}

/// A navigation stack whose screens can open searches and mails.
private struct SearchStack<Root: View>: View {
    @ViewBuilder let root: (_ show: @escaping (SearchRequest) -> Void) -> Root
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            root { path.append($0) }
                .navigationDestination(for: SearchRequest.self) { PushedResults(request: $0) }
                .navigationDestination(for: OpenMail.self) { PushedMail(open: $0) }
        }
    }
}

/// Results on top of another screen. Changing a filter changes them in place.
///
/// An empty request comes from the field on the start screen. Then the user can type at once, and is back on
/// the start screen when they cancel.
private struct PushedResults: View {
    @Environment(\.dismiss) private var dismiss
    @State var request: SearchRequest

    var body: some View {
        ResultsView(request: $request)
            .archiveSearch(in: request, placement: .bottom, isTyping: request == SearchRequest()) {
                request = $0
            } onEnd: {
                if request == SearchRequest() { withoutAnimation { dismiss() } }
            }
            .toolbarVisibility(.hidden, for: .tabBar)
    }
}

/// The start screen and the search on top of it look the same, so nothing should seem to move.
private func withoutAnimation(_ change: () -> Void) {
    var transaction = Transaction()
    transaction.disablesAnimations = true
    withTransaction(transaction, change)
}

private struct PushedMail: View {
    @State var open: OpenMail

    var body: some View {
        MailView(open: open) { open = $0 }
            .toolbarVisibility(.hidden, for: .tabBar)
    }
}

// MARK: - iPad

private struct ColumnsView: View {
    /// What the sidebar can show. A search is no entry of it, so the sidebar marks nothing then.
    private enum Item: Hashable {
        case overview
        case mails(SearchRequest)
    }

    @State private var item = Item.mails(SearchRequest())
    @State private var open: OpenMail?

    var body: some View {
        // Unlike a `Group`, a stack stays the same view when the columns change. The folders are loaded only once.
        ZStack {
            if item == .overview {
                // Nothing belongs next to the overview, so it gets the space of the list and the mail.
                NavigationSplitView {
                    sidebar
                } detail: {
                    NavigationStack { OverviewView { item = .mails($0) } }
                }
            } else {
                NavigationSplitView {
                    sidebar
                } content: {
                    ResultsView(request: request, selection: $open)
                        .navigationSplitViewColumnWidth(min: 340, ideal: 376)
                } detail: {
                    // Its own stack, so the toolbar of a mail belongs to this column.
                    NavigationStack {
                        if let open {
                            MailView(open: open) { self.open = $0 }
                        } else {
                            ContentUnavailableView("Keine Mail ausgewählt", systemImage: "envelope.open")
                        }
                    }
                }
            }
        }
        .loadsFolders()
    }

    private var sidebar: some View {
        ScrollViewReader { proxy in
            List(selection: selection) {
                entry(.mails(SearchRequest())) {
                    Label { Text("Neueste Mails") } icon: { Image(systemName: "archivebox").foregroundStyle(.tint) }
                }
                entry(.overview) {
                    Label { Text("Überblick") } icon: { Image(systemName: "chart.bar").foregroundStyle(.tint) }
                }
                FolderSections { folder, label in entry(.mails(folder)) { label } }
            }
            // The sidebar is a new one whenever the columns change, and starts at its top.
            .onAppear { proxy.scrollTo(item) }
        }
        .navigationTitle("Archiv")
        .settingsButton()
        .archiveSearch(in: request.wrappedValue, placement: .sidebar) { item = .mails($0) }
        // The same with two and with three columns.
        .navigationSplitViewColumnWidth(ideal: 280)
    }

    /// Something is always open, even if the sidebar has no entry for it.
    private var selection: Binding<Item?> {
        Binding {
            item
        } set: { new in
            if let new { item = new }
        }
    }

    /// What the list shows. The overview has no filters that a search could start from.
    private var request: Binding<SearchRequest> {
        Binding {
            if case .mails(let request) = item { request } else { SearchRequest() }
        } set: {
            item = .mails($0)
        }
    }

    /// The system fills a tapped entry with the accent colour, and its white text is hard to read on it in dark mode.
    /// These entries always look like the one that is selected at the start.
    private func entry(_ item: Item, @ViewBuilder label: () -> some View) -> some View {
        label()
            .foregroundStyle(Color(.label), Color(.secondaryLabel))
            .listRowBackground(item == self.item ? Capsule().fill(Color(.tertiarySystemFill)) : nil)
            .tag(item)
            .id(item)
    }
}
