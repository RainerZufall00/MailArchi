import Foundation
import MailArchiKit
import SwiftUI

// Dates of mails are wall clock times read as GMT, so everything here formats in GMT.
// See `MailDate` for the reason.

private let wallClock = Date.FormatStyle(timeZone: .gmt)

extension MailDate {
    /// "31. August 2026 um 17:30"
    var full: String {
        date.formatted(Date.FormatStyle(date: .long, time: .shortened, timeZone: .gmt))
    }

    /// "31.08.26"
    var numeric: String {
        date.formatted(wallClock.day(.twoDigits).month(.twoDigits).year(.twoDigits))
    }

    /// As short as the section header above allows: the time for today and yesterday, otherwise the day.
    func short(now: MailDate = .now()) -> String {
        let days = MailDate.calendar.dateComponents([.day], from: startOfDay, to: now.startOfDay).day ?? 0
        return (0...1).contains(days)
            ? date.formatted(wallClock.hour().minute())
            : date.formatted(wallClock.day(.twoDigits).month(.twoDigits))
    }
}

extension Date {
    /// "Dez. 2026"
    var shortMonth: String { formatted(wallClock.month(.abbreviated).year()) }

    /// "2026"
    var year: String { formatted(wallClock.year()) }
}

extension Period {
    /// "Juli 2026", "2026", "1. Juni – 31. Aug. 2026", "ab 1. Jan. 2020"
    var label: String {
        let day = wallClock.day().month(.abbreviated).year()
        switch (start, end) {
        case (let start?, let end?):
            if self == Period(.month, around: start) { return start.formatted(wallClock.month(.wide).year()) }
            if self == Period(.year, around: start) { return start.formatted(wallClock.year()) }
            if start == end { return start.formatted(day) }
            // Interval formats read the upper end as an instant, which here is the last day's midnight.
            return (start..<end).formatted(Date.IntervalFormatStyle(timeZone: .gmt).day().month(.abbreviated).year())
        case (let start?, nil): return String(localized: "ab \(start.formatted(day))")
        case (nil, let end?): return String(localized: "bis \(end.formatted(day))")
        case (nil, nil): return ""
        }
    }
}

extension [MailSummary].Section.Title {
    var text: Text {
        switch self {
        case .today: Text("Heute")
        case .yesterday: Text("Gestern")
        case .month(let start): Text(start.formatted(wallClock.month(.wide).year()))
        }
    }
}

extension MailSummary {
    var displaySubject: String {
        subject.isEmpty ? String(localized: "Kein Betreff") : subject
    }
}

extension MailOrder {
    var label: String {
        switch self {
        case .oldest: String(localized: "Älteste zuerst")
        case .sender: String(localized: "Absender A–Z")
        case .subject: String(localized: "Betreff A–Z")
        }
    }
}

extension MailDirection {
    var label: String {
        switch self {
        case .incoming: String(localized: "Empfangen")
        case .outgoing: String(localized: "Gesendet")
        }
    }
}

extension SearchRequest {
    /// Everything but the account, whose name only the archive knows.
    var label: String {
        [text, sender, subject, folder.map(FolderName.display), direction?.label, period?.label, order?.label]
            .compactMap(\.self).filter { !$0.isEmpty }
            .joined(separator: " · ")
    }
}

/// Names and symbols for the folders every mailbox has.
enum FolderName {
    static func display(_ path: String) -> String {
        path.split(separator: "/").map { $0.uppercased() == "INBOX" ? String(localized: "Posteingang") : String($0) }
            .joined(separator: " › ")
    }

    static func symbol(for name: String) -> String {
        switch name.lowercased() {
        case "inbox", "posteingang": "tray"
        case "sent", "sent items", "sent messages", "gesendet", "gesendete elemente", "gesendete objekte": "paperplane"
        case "drafts", "entwürfe": "square.and.pencil"
        case "trash", "deleted items", "papierkorb", "gelöscht", "gelöschte elemente": "trash"
        case "spam", "junk", "junk e-mail", "werbung": "xmark.bin"
        case "archive", "archiv": "archivebox"
        default: "folder"
        }
    }
}
