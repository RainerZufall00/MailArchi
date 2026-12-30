import Foundation
import Observation

/// Counts the mails for the overview.
///
/// Every count is a search, and with it an entry in the server's access log. So the past is counted once a day and
/// the present once an hour, however often the user comes back to the overview. One search follows the other: a big
/// archive takes a moment for each, and the server has other work, too.
@MainActor
@Observable
public final class OverviewModel {
    public private(set) var overview: Overview?
    public private(set) var topSenders: TopSenders?
    public var range = ChartRange()
    public private(set) var isLoading = false
    public private(set) var isCountingBars = false

    /// Why some numbers are old or missing.
    public var error: ArchiveError? { overviewError ?? barsError }

    private var overviewError: ArchiveError?
    private var barsError: ArchiveError?
    private var counted: [Period: MailBar] = [:]
    private var today = MailDate.now()
    /// When everything but the bars was brought up to date.
    public private(set) var loaded: Date?

    @ObservationIgnored private var restoring: Task<Void, Never>?
    private let api: any ArchiveAPI
    private let store: OfflineStore?

    private static let hour: TimeInterval = 60 * 60
    private static let day = 24 * hour
    /// The server sends 100 mails per page at most.
    private static let samplePages = 10
    /// Broken mails claim to be from 1970 or 1980.
    private static let earliestDay = MailDate.calendar.date(from: DateComponents(year: 1990, month: 1, day: 1))

    public init(api: any ArchiveAPI, store: OfflineStore?) {
        self.api = api
        self.store = store
    }

    // MARK: Chart

    /// The periods of the chart, the oldest first. Those without a bar aren't counted yet.
    public var periods: [Period] { range.periods(until: today) }

    public func bar(for period: Period) -> MailBar? { counted[period] }

    public var canGoBack: Bool {
        guard let oldest = overview?.oldest, let start = periods.first?.start else { return false }
        return oldest < start
    }

    // MARK: Loading

    /// Shows the last known numbers at once and brings them up to date if they are old.
    public func load(everything: Bool = false, now: Date = .now) async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        await restore()
        guard everything || overviewError != nil || !isFresh(loaded, for: Self.hour, now: now) else { return }
        // Counting takes a while. Until it fails again, the old error would only mislead.
        overviewError = nil
        do {
            overview = try await countOverview()
            if everything || !isFresh(topSenders?.counted, for: Self.day, now: now) {
                await save()
                topSenders = try await countSenders(now: now)
            }
            loaded = now
            await save()
        } catch {
            if !Task.isCancelled { overviewError = error }
        }
    }

    /// Counts what is missing in the current range. Bars appear one by one.
    public func loadBars(everything: Bool = false, now: Date = .now, today: MailDate = .now()) async {
        await restore()
        // The chart that asked may be gone by now, and nobody would end what starts here.
        guard !Task.isCancelled else { return }
        self.today = today
        let missing = periods.filter { period in
            // The current month and year still grow.
            let lifetime = period.contains(today) ? Self.hour : Self.day
            return everything || !isFresh(counted[period]?.counted, for: lifetime, now: now)
        }
        isCountingBars = !missing.isEmpty
        barsError = nil
        // After a change of the range, the next call is already counting.
        defer { if !Task.isCancelled { isCountingBars = false } }
        do {
            for period in missing {
                counted[period] = try await count(period, now: now)
            }
        } catch {
            if !Task.isCancelled { barsError = error }
        }
        await save()
    }

    /// Loads again what failed, and nothing else.
    public func retry(now: Date = .now, today: MailDate = .now()) async {
        let barsFailed = barsError != nil
        if overviewError != nil { await load(now: now) }
        if barsFailed { await loadBars(now: now, today: today) }
    }

    // MARK: Counting

    private func countOverview() async throws(ArchiveError) -> Overview {
        let stats = try await api.stats()
        let outgoing = try await api.count(SearchRequest(direction: .outgoing))
        let oldest = try await api.search(SearchRequest(period: Period(start: Self.earliestDay), order: .oldest), page: 1, pageSize: 1)

        var accounts: [Overview.AccountCount] = []
        let allAccounts = try await api.accounts()
        for account in allAccounts {
            // With a single account, its count is the total.
            let count = allAccounts.count == 1 ? stats.emails : try await api.count(SearchRequest(accountId: account.id))
            accounts.append(.init(account: account, count: count))
        }
        return Overview(stats: stats, outgoing: outgoing, accounts: accounts, oldest: oldest.items.first?.sentDate.startOfDay)
    }

    private func count(_ period: Period, now: Date) async throws(ArchiveError) -> MailBar {
        if let oldest = overview?.oldest, let end = period.end, end < oldest {
            return MailBar(period: period, incoming: 0, outgoing: 0, counted: now)
        }
        return MailBar(period: period, incoming: try await api.count(SearchRequest(period: period, direction: .incoming)),
                       outgoing: try await api.count(SearchRequest(period: period, direction: .outgoing)), counted: now)
    }

    private func countSenders(now: Date) async throws(ArchiveError) -> TopSenders {
        var counts: [String: Int] = [:]
        var sample = 0
        for page in 1...Self.samplePages {
            let answer = try await api.search(SearchRequest(direction: .incoming), page: page, pageSize: 100)
            for mail in answer.items { counts[mail.from.lowercased(), default: 0] += 1 }
            sample += answer.items.count
            if answer.items.isEmpty || sample >= answer.totalItems { break }
        }
        let senders = counts.map { TopSenders.Sender(address: $0.key, count: $0.value) }
            .sorted { ($1.count, $0.address) < ($0.count, $1.address) }
        return TopSenders(senders: Array(senders.prefix(5)), sample: sample, counted: now)
    }

    private func isFresh(_ counted: Date?, for lifetime: TimeInterval, now: Date) -> Bool {
        counted.map { now.timeIntervalSince($0) < lifetime } ?? false
    }

    // MARK: Storage

    private struct Stored: Codable {
        var overview: Overview?
        var topSenders: TopSenders?
        var bars: [MailBar]
        var loaded: Date?
    }

    /// Only once, also if two callers ask at the same time.
    private func restore() async {
        if restoring == nil {
            restoring = Task {
                guard let stored: Stored = await store?.value(.overview) else { return }
                overview = stored.overview
                topSenders = stored.topSenders
                loaded = stored.loaded
                counted = Dictionary(stored.bars.map { ($0.period, $0) }) { $1 }
            }
        }
        await restoring?.value
    }

    private func save() async {
        await store?.save(Stored(overview: overview, topSenders: topSenders, bars: Array(counted.values), loaded: loaded),
                          as: .overview)
    }
}
