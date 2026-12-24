import Foundation

/// The numbers at the top of the overview. The API has no single call for them, so they are counted one by one.
public struct Overview: Codable, Hashable, Sendable {
    public struct AccountCount: Codable, Identifiable, Hashable, Sendable {
        public var account: MailAccount
        public var count: Int
        public var id: Int { account.id }
    }

    public var stats: ArchiveStats
    public var outgoing: Int
    public var accounts: [AccountCount]
    /// The day of the oldest mail, or nil if the archive is empty.
    public var oldest: Date?

    public var incoming: Int { max(0, stats.emails - outgoing) }

    /// How many different domains the accounts belong to.
    public var domains: Int {
        Set(accounts.compactMap { $0.account.emailAddress.split(separator: "@").last?.lowercased() }).count
    }
}

/// Who writes the most, counted in a sample of the newest mails.
public struct TopSenders: Codable, Hashable, Sendable {
    public struct Sender: Codable, Identifiable, Hashable, Sendable {
        public var address: String
        public var count: Int
        public var id: String { address }
    }

    /// The most frequent one first.
    public var senders: [Sender]
    /// How many mails were looked at.
    public var sample: Int
    var counted: Date
}

/// One bar of the chart.
public struct MailBar: Codable, Identifiable, Hashable, Sendable {
    public var period: Period
    public var incoming: Int
    public var outgoing: Int
    var counted: Date

    public var total: Int { incoming + outgoing }
    public var id: Period { period }
}

/// The part of the archive's history the chart shows.
public struct ChartRange: Hashable, Sendable {
    public enum Unit: Hashable, Sendable, CaseIterable {
        case month, year

        public var component: Calendar.Component { self == .month ? .month : .year }
        var count: Int { self == .month ? 12 : 10 }
    }

    public var unit: Unit
    /// 0 for the range that ends today, 1 for the one before, and so on.
    public var offset: Int

    public init(_ unit: Unit = .month, offset: Int = 0) {
        self.unit = unit
        self.offset = offset
    }

    /// One period per bar, the oldest first.
    func periods(until today: MailDate) -> [Period] {
        let calendar = MailDate.calendar
        guard let current = calendar.dateInterval(of: unit.component, for: today.date)?.start else { return [] }
        return (0..<unit.count).reversed()
            .compactMap { calendar.date(byAdding: unit.component, value: -$0 - offset * unit.count, to: current) }
            .map { Period(unit.component, around: $0) }
    }
}
