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
    private enum Item: Hashable {
        case newest, overview
        case folder(SearchRequest)
    }

    @State private var item: Item? = .newest
    @State private var request = SearchRequest()
    @State private var open: OpenMail?

    var body: some View {
        NavigationSplitView {
            List(selection: $item) {
                entry(.newest) {
                    Label { Text("Neueste Mails") } icon: { Image(systemName: "archivebox").foregroundStyle(.tint) }
                }
                entry(.overview) {
                    Label { Text("Überblick") } icon: { Image(systemName: "chart.bar").foregroundStyle(.tint) }
                }
                FolderSections { folder, label in entry(.folder(folder)) { label } }
            }
            .loadsFolders()
            .navigationTitle("Archiv")
            .settingsButton()
            .archiveSearch(in: request, placement: .sidebar, onSearch: show)
        } content: {
            Group {
                if item == .overview {
                    OverviewView(onShow: show)
                } else {
                    ResultsView(request: $request, selection: $open)
                }
            }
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
        .onChange(of: item) { _, item in
            switch item {
            case .newest: request = SearchRequest()
            case .folder(let folder): request = folder
            case .overview, nil: break
            }
        }
        .onChange(of: request) { _, request in
            // The sidebar must not mark something the list no longer shows.
            switch item {
            case .newest where request != SearchRequest(): item = nil
            case .folder(let folder) where request.folder != folder.folder: item = nil
            default: break
            }
        }
    }

    /// The system fills a tapped entry with the accent colour, and its white text is hard to read on it in dark mode.
    /// These entries always look like the one that is selected at the start.
    private func entry(_ item: Item, @ViewBuilder label: () -> some View) -> some View {
        label()
            .foregroundStyle(Color(.label), Color(.secondaryLabel))
            .listRowBackground(item == self.item ? Capsule().fill(Color(.tertiarySystemFill)) : nil)
            .tag(item)
    }

    private func show(_ request: SearchRequest) {
        self.request = request
        // A search belongs to no entry of the sidebar.
        item = nil
    }
}
