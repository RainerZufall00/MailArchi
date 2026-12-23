import Foundation

/// A range of days, both ends included and both optional.
public struct Period: Codable, Hashable, Sendable {
    /// The first day, as midnight in `MailDate.calendar`.
    public var start: Date?
    /// The last day, as midnight in `MailDate.calendar`.
    public var end: Date?

    public init(start: Date? = nil, end: Date? = nil) {
        self.start = start.map(MailDate.calendar.startOfDay)
        self.end = end.map(MailDate.calendar.startOfDay)
        // Dates picked in the wrong order are more likely a slip than a wish for no results.
        if let first = self.start, let last = self.end, first > last {
            swap(&self.start, &self.end)
        }
    }

    /// The whole day, week, month or year around a date.
    public init(_ component: Calendar.Component, around date: Date) {
        let interval = MailDate.calendar.dateInterval(of: component, for: date)
        self.init(start: interval?.start ?? date, end: interval?.end.addingTimeInterval(-1) ?? date)
    }

    public func contains(_ date: MailDate) -> Bool {
        let day = date.startOfDay
        return (start.map { $0 <= day } ?? true) && (end.map { day <= $0 } ?? true)
    }

    /// `2025-07-01`, the form the server reads without any time zone.
    static func queryValue(_ day: Date) -> String {
        day.formatted(.iso8601.year().month().day())
    }
}
