import MailArchiKit
import SwiftUI

/// The main screen: tabs on the iPhone, three columns where there is room for them.
struct ArchiveView: View {
    @Environment(Archive.self) private var archive
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    @State private var place = Place()

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                ColumnsView(place: $place)
            } else {
                TabsView(place: $place, tab: place.page == .overview ? .overview : .archive)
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

/// Where the user is. Tabs and columns hand it to each other when an iPhone Duo is unfolded, a large iPhone is turned
/// or a window on the iPad becomes narrow.
nonisolated struct Place: Equatable {
    nonisolated enum Page: Hashable {
        case overview
        case mails(SearchRequest)
    }

    var page = Page.mails(SearchRequest())
    var open: OpenMail?

    /// The screens that lie on top of the start screen when there is only one column.
    var path: NavigationPath {
        var path = NavigationPath()
        guard case .mails(let request) = page else { return path }
        if request != SearchRequest() { path.append(request) }
        if let open { path.append(open) }
        return path
    }
}

// MARK: - iPhone

private struct TabsView: View {
    enum Item { case archive, folders, overview }

    @Binding var place: Place
    @State var tab: Item

    var body: some View {
        TabView(selection: $tab) {
            Tab("Archiv", systemImage: "archivebox", value: Item.archive) {
                SearchStack(place: $place, path: place.path) { show in
                    // The start screen always shows the newest mails. Searches and filters open on top of it.
                    ResultsView(request: Binding { SearchRequest() } set: { show($0) })
                        .safeAreaBar(edge: .bottom) {
                            SearchFieldButton { withoutAnimation { show(SearchRequest()) } }
                        }
                        .settingsButton()
                }
            }
            Tab("Ordner", systemImage: "folder", value: Item.folders) {
                SearchStack(place: $place) { _ in FoldersView() }
            }
            Tab("Überblick", systemImage: "chart.bar", value: Item.overview) {
                SearchStack(place: $place, start: .overview) { show in OverviewView(onShow: show) }
            }
        }
    }
}

/// A navigation stack whose screens can open searches and mails.
private struct SearchStack<Root: View>: View {
    @Binding var place: Place
    /// What the root shows.
    var start = Place.Page.mails(SearchRequest())
    @State var path = NavigationPath()
    @ViewBuilder let root: (_ show: @escaping (SearchRequest) -> Void) -> Root

    /// What the screens on top of the root show, by their depth. The path can't tell, because lists and mails change
    /// in place.
    @State private var places: [Int: Place] = [:]

    var body: some View {
        NavigationStack(path: $path) {
            root { path.append($0) }
                .navigationDestination(for: SearchRequest.self) { request in
                    PushedResults(request: request) { places[1] = Place(page: .mails($0)) }
                }
                .navigationDestination(for: OpenMail.self) { open in
                    // Nothing opens on top of a mail, so it is always the last one.
                    PushedMail(open: open) { places[path.count] = Place(page: .mails($0.list.request), open: $0) }
                }
        }
        // Also when the user comes back to this tab.
        .onAppear { if let current { place = current } }
        .onChange(of: current) { if let current { place = current } }
    }

    private var current: Place? { path.isEmpty ? Place(page: start) : places[path.count] }
}

/// Results on top of another screen. Changing a filter changes them in place.
///
/// An empty request comes from the field on the start screen. Then the user can type at once, and is back on
/// the start screen when they cancel.
private struct PushedResults: View {
    @Environment(\.dismiss) private var dismiss
    @State var request: SearchRequest
    let onShow: (SearchRequest) -> Void

    var body: some View {
        ResultsView(request: $request)
            .onChange(of: request, initial: true) { onShow(request) }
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
    let onShow: (OpenMail) -> Void

    var body: some View {
        MailView(open: open) { open = $0 }
            .onChange(of: open, initial: true) { onShow(open) }
            .toolbarVisibility(.hidden, for: .tabBar)
    }
}

// MARK: - iPad

private struct ColumnsView: View {
    /// The page is what the sidebar marks. A search is no entry of it, so the sidebar marks nothing then.
    @Binding var place: Place
    /// Only for the iPhone. The iPad knows best how many columns it has room for.
    @State private var columns = NavigationSplitViewVisibility.doubleColumn

    var body: some View {
        // Unlike a `Group`, a stack stays the same view when the columns change. The folders are loaded only once.
        ZStack {
            if place.page == .overview {
                // Nothing belongs next to the overview, so it gets the space of the list and the mail.
                NavigationSplitView {
                    sidebar
                } detail: {
                    NavigationStack { OverviewView { place.page = .mails($0) } }
                }
            } else if UIDevice.current.userInterfaceIdiom == .phone {
                NavigationSplitView(columnVisibility: $columns) { sidebar } content: { list } detail: { mail }
            } else {
                NavigationSplitView { sidebar } content: { list } detail: { mail }
            }
        }
        .loadsFolders()
    }

    private var list: some View {
        ResultsView(request: request, selection: $place.open)
            .navigationSplitViewColumnWidth(min: 340, ideal: 376)
    }

    /// Its own stack, so the toolbar of a mail belongs to this column.
    private var mail: some View {
        NavigationStack {
            if let open = place.open {
                MailView(open: open) { place.open = $0 }
            } else {
                ContentUnavailableView("Keine Mail ausgewählt", systemImage: "envelope.open")
            }
        }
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
            .onAppear { proxy.scrollTo(place.page) }
        }
        .navigationTitle("Archiv")
        .settingsButton()
        .archiveSearch(in: request.wrappedValue, placement: .sidebar) { choose(.mails($0)) }
        // The same with two and with three columns.
        .navigationSplitViewColumnWidth(ideal: 280)
    }

    /// Something is always open, even if the sidebar has no entry for it.
    private var selection: Binding<Place.Page?> {
        Binding {
            place.page
        } set: { new in
            if let new { choose(new) }
        }
    }

    /// For choices in the sidebar. On an iPhone it lies on top of the list and has to make way for it.
    private func choose(_ page: Place.Page) {
        place.page = page
        columns = .doubleColumn
    }

    /// What the list shows. The overview has no filters that a search could start from.
    private var request: Binding<SearchRequest> {
        Binding {
            if case .mails(let request) = place.page { request } else { SearchRequest() }
        } set: {
            place.page = .mails($0)
        }
    }

    /// The system fills a tapped entry with the accent colour, and its white text is hard to read on it in dark mode.
    /// These entries always look like the one that is selected at the start.
    private func entry(_ page: Place.Page, @ViewBuilder label: () -> some View) -> some View {
        label()
            .foregroundStyle(Color(.label), Color(.secondaryLabel))
            .listRowBackground(page == place.page ? Capsule().fill(Color(.tertiarySystemFill)) : nil)
            .tag(page)
            .id(page)
    }
}
