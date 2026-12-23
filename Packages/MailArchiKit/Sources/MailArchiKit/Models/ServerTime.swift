import Foundation

/// Reads and writes the server's JSON.
///
/// The server sends times without a time zone (`2025-07-01T00:30:00`), which Foundation's ISO 8601
/// strategies reject. All digits are read as if they were GMT; what they mean differs per field:
/// `lastSync` really is GMT, `sentDate` is the server's local time and therefore wrapped in `MailDate`.
public enum ArchiveJSON {
    public static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            guard let date = date(from: text) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a server time: \(text)")
            }
            return date
        }
        return decoder
    }

    /// Writes the same shape the server sends, for mails stored on the device.
    public static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    /// Fractions of a second and anything else after the seconds are ignored.
    static func date(from text: String) -> Date? {
        try? Date(String(text.prefix(19)) + "Z", strategy: .iso8601)
    }
}

/// When a mail was sent, as the clock on the server's wall showed it.
///
/// The API doesn't say which time zone the server uses, so this value is shown exactly as received
/// and never converted. Use `MailDate.calendar` for all calculations and formatting.
public struct MailDate: Codable, Hashable, Comparable, Sendable {
    /// The wall clock digits, read as GMT.
    public let date: Date

    public init(_ date: Date) {
        self.date = date
    }

    public init(from decoder: Decoder) throws {
        date = try decoder.singleValueContainer().decode(Date.self)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(date)
    }

    public static func < (left: MailDate, right: MailDate) -> Bool {
        left.date < right.date
    }

    /// The calendar that turns a `MailDate` back into the digits the server sent.
    public static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        calendar.firstWeekday = 2
        return calendar
    }()

    /// The user's current wall clock time, comparable with the times of mails.
    public static func now(_ now: Date = .now, in timeZone: TimeZone = .current) -> MailDate {
        MailDate(now.addingTimeInterval(TimeInterval(timeZone.secondsFromGMT(for: now))))
    }

    /// The first moment of this day.
    public var startOfDay: Date {
        Self.calendar.startOfDay(for: date)
    }
}
