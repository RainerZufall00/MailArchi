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
    private(set) var pinnedSearches: [SearchRequest] = []
    /// Mails that can be read without a connection, the one opened last first.
    private(set) var recentMails: [MailSummary] = []
    private var lastRefresh: Date?

    var isDemo: Bool { address == nil }

    convenience init(server: Server, login: Login) {
        self.init(id: server.id, address: server.address,
                  api: ArchiveClient(address: server.address, key: login.key, headers: login.headers),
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
        pinnedSearches = await store.value(.pinnedSearches) ?? []
        foldedAccounts = await store.value(.foldedAccounts) ?? []
        await refresh()
    }

    /// The app is back at the front. After a longer break everything is out of date, and so is the "today" of the list.
    func refreshAfterBreak() async {
        guard let lastRefresh else { return }
        if lastRefresh.timeIntervalSinceNow < -3600 || !Calendar.current.isDateInToday(lastRefresh) {
            await refresh()
            await overview.load()
            await overview.loadBars()
        } else {
            await retryConnection()
        }
    }

    /// The user may have turned on the VPN in the meantime. Only what found no server is loaded again.
    private func retryConnection() async {
        if case .failed(let error) = newest.phase, error.isConnectionProblem {
            await refresh()
        } else if folderProblem?.isConnectionProblem == true {
            await loadFolders()
        }
        if overview.error?.isConnectionProblem == true { await overview.retry() }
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
        // The server answers again, so the folders needn't wait for the user to ask.
        if folderProblem != nil { await loadFolders() }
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
            // Closing the choice of a folder cancels the request. That's no failure to report.
            if !Task.isCancelled { folderProblem = error }
        }
    }

    func fold(_ account: MailAccount.ID, _ isFolded: Bool) {
        if isFolded { foldedAccounts.insert(account) } else { foldedAccounts.remove(account) }
        let accounts = foldedAccounts
        Task { await store.save(accounts, as: .foldedAccounts) }
    }

    // MARK: Searches

    /// Finds what a sentence means. Without the language model, its words have to do.
    func request(for sentence: String) async -> SearchRequest {
        guard SentenceSearch.isAvailable, sentence.split(separator: " ").count > 1,
              let request = try? await SentenceSearch.request(for: sentence) else { return SearchRequest(text: sentence) }
        return await api.search(for: request)
    }

    /// One line that says what a search looks for.
    func label(for request: SearchRequest) -> String {
        // A folder says enough about where it is.
        let account = request.folder == nil ? accounts.first { $0.id == request.accountId }?.name : nil
        return [account, request.label].compactMap(\.self).filter { !$0.isEmpty }.joined(separator: " · ")
    }

    func pin(_ request: SearchRequest, _ isPinned: Bool = true) {
        pinnedSearches.removeAll { $0 == request }
        if isPinned { pinnedSearches.append(request) }
        let searches = pinnedSearches
        Task { await store.save(searches, as: .pinnedSearches) }
    }

    func remember(_ request: SearchRequest) {
        guard !request.text.allSatisfy(\.isWhitespace) || request.sender != nil else { return }
        recentSearches = Array(([request] + recentSearches.filter { $0 != request }).prefix(10))
        saveRecentSearches()
    }

    func forget(_ searches: [SearchRequest]) {
        recentSearches.removeAll(where: searches.contains)
        saveRecentSearches()
    }

    private func saveRecentSearches() {
        let searches = recentSearches
        Task { await store.save(searches, as: .recentSearches) }
    }

    // MARK: Stored data

    func clearStore() async {
        await store.removeCopies()
        recentMails = []
        recentSearches = []
    }
}
