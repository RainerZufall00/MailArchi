import Foundation
import Observation

/// The numbers on the overview tab. The API has no single call for them, so they are counted one by one.
public struct Overview: Codable, Hashable, Sendable {
    public struct Month: Codable, Identifiable, Hashable, Sendable {
        /// The first day of the month.
        public var start: Date
        public var count: Int
        public var id: Date { start }

        public var period: Period { Period(.month, around: start) }
    }

    public struct AccountCount: Codable, Identifiable, Hashable, Sendable {
        public var account: MailAccount
        public var count: Int
        public var id: Int { account.id }
    }

    public var stats: ArchiveStats
    public var outgoing: Int
    public var accounts: [AccountCount]
    /// Oldest first, the current month last.
    public var months: [Month]
    /// When the past months were counted.
    var monthsCounted: Date

    public var incoming: Int { max(0, stats.emails - outgoing) }
}

@MainActor
@Observable
public final class OverviewModel {
    public private(set) var overview: Overview?
    public private(set) var error: ArchiveError?
    public private(set) var isLoading = false

    private let api: any ArchiveAPI
    private let store: OfflineStore?

    /// Past months hardly change, and every count is an entry in the server's access log.
    private static let monthsStayFresh: TimeInterval = 24 * 60 * 60
    private nonisolated static let monthCount = 12

    public init(api: any ArchiveAPI, store: OfflineStore?) {
        self.api = api
        self.store = store
    }

    /// Shows the last known numbers at once and brings them up to date.
    public func load(everything: Bool = false, now: Date = .now, today: MailDate = .now()) async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        if overview == nil { overview = await store?.value(.overview) }
        do {
            let new = try await count(reusing: everything ? nil : overview, now: now, today: today)
            overview = new
            error = nil
            await store?.save(new, as: .overview)
        } catch {
            if !Task.isCancelled { self.error = error }
        }
    }

    private func count(reusing old: Overview?, now: Date, today: MailDate) async throws(ArchiveError) -> Overview {
        let stats = try await api.stats()
        let outgoing = try await api.count(SearchRequest(direction: .outgoing))

        var accounts: [Overview.AccountCount] = []
        let allAccounts = try await api.accounts()
        for account in allAccounts {
            // With a single account, its count is the total.
            let count = allAccounts.count == 1 ? stats.emails : try await api.count(SearchRequest(accountId: account.id))
            accounts.append(.init(account: account, count: count))
        }

        var known: [Date: Int] = [:]
        var counted = now
        if let old, now.timeIntervalSince(old.monthsCounted) < Self.monthsStayFresh {
            // The newest month was still running when it was counted.
            known = Dictionary(uniqueKeysWithValues: old.months.dropLast().map { ($0.start, $0.count) })
            counted = old.monthsCounted
        }
        var months: [Overview.Month] = []
        for start in Self.lastMonths(until: today) {
            // One after the other: a big archive takes a moment per count, and the server has other work, too.
            let count = if let count = known[start] { count } else {
                try await api.count(SearchRequest(period: Period(.month, around: start)))
            }
            months.append(.init(start: start, count: count))
        }
        return Overview(stats: stats, outgoing: outgoing, accounts: accounts, months: months, monthsCounted: counted)
    }

    nonisolated static func lastMonths(until today: MailDate) -> [Date] {
        let calendar = MailDate.calendar
        guard let current = calendar.dateInterval(of: .month, for: today.date)?.start else { return [] }
        return (0..<monthCount).reversed().compactMap { calendar.date(byAdding: .month, value: -$0, to: current) }
    }
}
