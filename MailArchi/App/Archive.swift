import MailArchiKit
import SwiftUI

/// The open archive: the server and everything the screens share.
@Observable
final class Archive: Identifiable {
    let id: UUID
    /// Nil in the demo.
    let address: ServerAddress?
    let api: any ArchiveAPI
    let store: OfflineStore
    /// The newest mails of all accounts.
    let newest: MailList
    let overview: OverviewModel

    private(set) var accounts: [MailAccount] = []
    /// The folder trees by account.
    private(set) var folders: [MailAccount.ID: [FolderNode]] = [:]
    private(set) var folderProblem: ArchiveError?
    /// The folders whose subfolders are visible, by account.
    var unfoldedFolders: [MailAccount.ID: Set<FolderNode.ID>] = [:]
    /// The accounts whose folders are hidden.
    private(set) var foldedAccounts: Set<MailAccount.ID> = []
    private(set) var recentSearches: [SearchRequest] = []
    /// Mails that can be read without a connection, the one opened last first.
    private(set) var recentMails: [MailSummary] = []
    private var lastRefresh: Date?

    var isDemo: Bool { address == nil }

    convenience init(server: Server, key: String) {
        self.init(id: server.id, address: server.address, api: ArchiveClient(address: server.address, key: key),
                  directory: URL.applicationSupportDirectory.appending(path: "Archives/\(server.id)"))
    }

    static func demo() -> Archive {
        let directory = URL.temporaryDirectory.appending(path: "Demo")
        try? FileManager.default.removeItem(at: directory)
        // The language the app is shown in, which isn't always the one of the device.
        let isGerman = Bundle.main.preferredLocalizations.first == "de"
        return Archive(id: UUID(), address: nil, api: DemoArchive(language: isGerman ? .german : .english), directory: directory)
    }

    private init(id: UUID, address: ServerAddress?, api: any ArchiveAPI, directory: URL) {
        self.id = id
        self.address = address
        self.api = api
        store = OfflineStore(directory: directory)
        newest = MailList(SearchRequest(), api: api)
        overview = OverviewModel(api: api, store: store)
    }

    // MARK: Loading

    /// Shows what is stored from the last visit, then asks the server.
    func start() async {
        newest.prefill(await store.value(.newestMails) ?? [])
        accounts = await store.value(.accounts) ?? []
        recentSearches = await store.value(.recentSearches) ?? []
        foldedAccounts = await store.value(.foldedAccounts) ?? []
        await refresh()
    }

    /// The app is back at the front. After a longer break everything is out of date, and so is the "today" of the list.
    func refreshAfterBreak() async {
        guard let lastRefresh, lastRefresh.timeIntervalSinceNow < -3600 || !Calendar.current.isDateInToday(lastRefresh) else { return }
        await refresh()
        await overview.load()
        await overview.loadBars()
    }

    func refresh() async {
        lastRefresh = .now
        recentMails = await store.recentMails()
        await newest.reload()
        guard newest.phase == .ready else { return }
        await store.save(newest.mails, as: .newestMails)
        if let accounts = try? await api.accounts() {
            self.accounts = accounts
            await store.save(accounts, as: .accounts)
        }
    }

    func list(for request: SearchRequest) -> MailList {
        request == newest.request ? newest : MailList(request, api: api)
    }

    func loadFolders() async {
        do {
            accounts = try await api.accounts()
            for account in accounts {
                folders[account.id] = try await api.folders(of: account.id)
            }
            folderProblem = nil
        } catch {
            folderProblem = error
        }
    }

    func fold(_ account: MailAccount.ID, _ isFolded: Bool) {
        if isFolded { foldedAccounts.insert(account) } else { foldedAccounts.remove(account) }
        let accounts = foldedAccounts
        Task { await store.save(accounts, as: .foldedAccounts) }
    }

    // MARK: Recent searches

    func remember(_ request: SearchRequest) {
        guard !request.text.allSatisfy(\.isWhitespace) || request.sender != nil else { return }
        recentSearches = Array(([request] + recentSearches.filter { $0 != request }).prefix(10))
        saveRecentSearches()
    }

    func forgetSearches(at offsets: IndexSet) {
        recentSearches.remove(atOffsets: offsets)
        saveRecentSearches()
    }

    private func saveRecentSearches() {
        let searches = recentSearches
        Task { await store.save(searches, as: .recentSearches) }
    }

    // MARK: Stored data

    func clearStore() async {
        await store.removeAll()
        recentMails = []
        recentSearches = []
    }
}
