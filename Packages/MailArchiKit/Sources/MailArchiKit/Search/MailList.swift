import Foundation
import Observation

/// The mails a search finds, loaded page by page while scrolling.
@MainActor
@Observable
public final class MailList {
    public enum Phase: Hashable, Sendable {
        case loading
        case ready
        case failed(ArchiveError)
    }

    public let request: SearchRequest
    public private(set) var mails: [MailSummary] = []
    public private(set) var total = 0
    public private(set) var phase = Phase.loading
    /// Whether `phase` is about more mails at the end of the list, and not about the list as a whole.
    public private(set) var isAtEnd = false

    private let api: any ArchiveAPI
    private let pageSize: Int
    private var nextPage = 1
    private var hasLoaded = false

    public init(_ request: SearchRequest, api: any ArchiveAPI, pageSize: Int = 50) {
        self.request = request
        self.api = api
        self.pageSize = pageSize
    }

    /// Shows mails from the last visit until the server has answered.
    public func prefill(_ known: [MailSummary]) {
        if mails.isEmpty { mails = known }
    }

    public var hasMore: Bool { phase == .ready && mails.count < total }

    /// Loads the first page unless that already happened, so coming back to the list keeps its position.
    public func loadIfNeeded() async {
        if !hasLoaded { await reload() }
    }

    /// The mails above and below in the list.
    public func neighbors(of mail: MailSummary) -> (previous: MailSummary?, next: MailSummary?) {
        guard let index = mails.firstIndex(where: { $0.id == mail.id }) else { return (nil, nil) }
        return (index > 0 ? mails[index - 1] : nil, index + 1 < mails.count ? mails[index + 1] : nil)
    }

    /// Loads the first page again. Shown mails stay until the new ones are there.
    public func reload() async {
        await load(page: 1)
    }

    /// Call it when a row appears. Loads the next page shortly before the end of the list is reached.
    public func loadMore(after mail: MailSummary) async {
        guard hasMore, mails.suffix(10).contains(where: { $0.id == mail.id }) else { return }
        await loadNextPage()
    }

    /// Also continues after a failure.
    public func loadNextPage() async {
        await load(page: nextPage)
    }

    private func load(page: Int) async {
        phase = .loading
        isAtEnd = page > 1
        do {
            let answer = try await api.search(request, page: page, pageSize: pageSize)
            // Mails archived in the meantime move others to the next page, which would show them twice.
            let shown = page == 1 ? [] : mails
            let ids = Set(shown.map(\.id))
            mails = shown + answer.items.filter { !ids.contains($0.id) }
            // An empty page means the end, whatever the total says. Otherwise the list would ask forever.
            total = answer.items.isEmpty ? mails.count : answer.totalItems
            nextPage = page + 1
            hasLoaded = true
            phase = .ready
        } catch {
            // Leaving the screen cancels the request. That's no failure to report.
            phase = Task.isCancelled ? .ready : .failed(error)
        }
    }
}

extension [MailSummary] {
    public struct Section: Identifiable, Hashable, Sendable {
        public enum Title: Hashable, Sendable {
            case today, yesterday
            /// The first day of a month.
            case month(Date)
        }

        public var title: Title
        public var mails: [MailSummary]
        public var id: Title { title }
    }

    /// Groups mails, sorted by date, the way the list shows them: today, yesterday, then by month.
    public func sections(now: MailDate = .now()) -> [Section] {
        let calendar = MailDate.calendar
        let today = now.startOfDay
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)
        var sections: [Section] = []
        for mail in self {
            let day = mail.sentDate.startOfDay
            let title: Section.Title = switch day {
            case today: .today
            case yesterday: .yesterday
            default: .month(calendar.dateInterval(of: .month, for: day)?.start ?? day)
            }
            if sections.last?.title == title {
                sections[sections.count - 1].mails.append(mail)
            } else {
                sections.append(Section(title: title, mails: [mail]))
            }
        }
        return sections
    }
}
