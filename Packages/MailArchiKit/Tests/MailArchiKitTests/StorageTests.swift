import Foundation
import Testing
@testable import MailArchiKit

struct OfflineStoreTests {
    private let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    private func stored(_ id: Int, text: String = "Hallo") -> StoredMail {
        StoredMail(mail: MailDetail(summary: summary(id), textBody: text),
                   images: [InlineImage(contentID: "a", contentType: "image/png", data: Data([1, 2, 3]))])
    }

    @Test func givesBackWhatWasSaved() async {
        let store = OfflineStore(directory: directory)
        await store.save(stored(1))
        #expect(await store.open(mail: 1) == stored(1))
        #expect(await store.open(mail: 2) == nil)
        await store.removeAll()
        #expect(await store.open(mail: 1) == nil)
        #expect(await store.size() == 0)
    }

    @Test func forgetsTheMailsOpenedLongestAgo() async throws {
        let store = OfflineStore(directory: directory, maxMails: 2)
        for id in 1...2 {
            await store.save(stored(id))
            try await Task.sleep(for: .milliseconds(20))
        }
        _ = await store.open(mail: 1)
        try await Task.sleep(for: .milliseconds(20))
        await store.save(stored(3))
        #expect(await store.recentMails().map(\.id) == [3, 1])
        await store.removeAll()
    }

    @Test func staysBelowItsSizeLimit() async throws {
        let store = OfflineStore(directory: directory, maxBytes: 5000)
        await store.save(stored(1, text: String(repeating: "a", count: 3000)))
        try await Task.sleep(for: .milliseconds(20))
        await store.save(stored(2, text: String(repeating: "b", count: 9000)))
        // Bigger than the limit, but it is the one being read.
        #expect(await store.recentMails().map(\.id) == [2])
        await store.removeAll()
    }

    @Test func keepsAttachmentNames() async throws {
        let store = OfflineStore(directory: directory)
        let attachment = MailAttachment(id: 4, fileName: "Prüfprotokoll März.pdf", contentType: "application/pdf", size: 3)
        #expect(await store.attachment(attachment, of: 1) == nil)
        let file = try await store.save(Data("PDF".utf8), as: attachment, of: 1)
        #expect(file.lastPathComponent == "Prüfprotokoll März.pdf")
        #expect(await store.attachment(attachment, of: 1) == file)
        await store.removeAll()
    }

    @Test(arguments: [("../../boese.sh", "_.._boese.sh"), ("a/b:c.pdf", "a_b_c.pdf"), ("..", "attachment"), ("", "attachment")])
    func defusesFileNames(name: String, safe: String) {
        #expect(OfflineStore.safeName(name) == safe)
    }

    @Test func keepsValues() async {
        let store = OfflineStore(directory: directory)
        await store.save([SearchRequest(text: "Rechnung")], as: .recentSearches)
        #expect(await store.value(.recentSearches) == [SearchRequest(text: "Rechnung")])
        let nothing: Overview? = await store.value(.overview)
        #expect(nothing == nil)
        await store.removeAll()
    }

    @Test func removingCopiesKeepsPinnedSearches() async throws {
        let store = OfflineStore(directory: directory)
        let pinned = [SearchRequest(text: "Rechnung")]
        await store.save(pinned, as: .pinnedSearches)
        await store.save([summary(1)], as: .newestMails)
        #expect(await store.size() > 0)
        await store.removeCopies()
        #expect(await store.size() == 0)
        #expect(await store.value(.pinnedSearches) == pinned)
        let mails: [MailSummary]? = await store.value(.newestMails)
        #expect(mails == nil)
        await store.removeAll()
    }
}

@MainActor
struct OverviewTests {
    private let today = wallClock("2026-12-23")
    private let morning = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func countsTheArchive() async throws {
        let api = FakeAPI { request, _ in
            request.order == .oldest ? MailPage(items: [summary(1, sent: "2019-03-04")], totalItems: 90)
                : MailPage(items: [], totalItems: request.direction == .outgoing ? 30 : 5)
        }
        let model = OverviewModel(api: api, store: nil)
        await model.load()
        let overview = try #require(model.overview)
        #expect(overview.incoming == 70)
        #expect(overview.accounts.map(\.count) == [5, 5])
        #expect(overview.domains == 1)
        #expect(overview.oldest == wallClock("2019-03-04").date)
        // Sent mails, the oldest one, two accounts, one page of senders. Each one is an entry in the server's access log.
        #expect(await api.searches.count == 5)
    }

    @Test func countsBothDirectionsPerMonth() async {
        let api = FakeAPI { request, _ in MailPage(items: [], totalItems: request.direction == .outgoing ? 3 : 5) }
        let model = OverviewModel(api: api, store: nil)
        await model.loadBars(today: today)
        #expect(model.periods.count == 12)
        #expect(model.periods.first == period("2026-01-01", "2026-01-31"))
        #expect(model.periods.last == period("2026-12-01", "2026-12-31"))
        #expect(model.bar(for: model.periods[0])?.incoming == 5)
        #expect(model.bar(for: model.periods[0])?.outgoing == 3)
        #expect(await api.searches.count == 24)
    }

    @Test func countsThePastOncePerDay() async {
        let api = FakeAPI()
        let model = OverviewModel(api: api, store: nil)
        await model.loadBars(now: morning, today: today)
        await model.loadBars(now: morning.addingTimeInterval(3000), today: today)
        #expect(await api.searches.count == 24)
        // Only the current month.
        await model.loadBars(now: morning.addingTimeInterval(3600), today: today)
        #expect(await api.searches.count == 24 + 2)
        await model.loadBars(now: morning.addingTimeInterval(25 * 3600), today: today)
        #expect(await api.searches.count == 24 + 2 + 24)
        await model.loadBars(everything: true, now: morning.addingTimeInterval(26 * 3600), today: today)
        #expect(await api.searches.count == 24 + 2 + 24 + 24)
    }

    /// Turning an iPhone shows the chart, takes it away and shows another one.
    @Test func doesNotSeemToCountForAChartThatIsGone() async {
        let model = OverviewModel(api: FakeAPI(), store: nil)
        let gone = Task { await model.loadBars(now: morning, today: today) }
        gone.cancel()
        await gone.value
        #expect(!model.isCountingBars)
        await model.loadBars(now: morning, today: today)
        #expect(!model.isCountingBars)
        #expect(model.bar(for: model.periods[0]) != nil)
    }

    @Test func goesBackAsFarAsThereAreMails() async {
        let api = FakeAPI { request, _ in
            MailPage(items: request.order == .oldest ? [summary(1, sent: "2024-06-10")] : [], totalItems: 1)
        }
        let model = OverviewModel(api: api, store: nil)
        await model.load()
        await model.loadBars(today: today)
        #expect(model.canGoBack)
        model.range.offset = 2
        let searches = await api.searches.count
        await model.loadBars(today: today)
        #expect(model.periods.first == period("2024-01-01", "2024-01-31"))
        #expect(!model.canGoBack)
        #expect(model.bar(for: model.periods[0])?.total == 0)
        // January to May are before the first mail, so nobody has to ask.
        #expect(await api.searches.count == searches + 7 * 2)

        model.range = ChartRange(.year)
        #expect(model.periods.count == 10)
        #expect(model.periods.last == period("2026-01-01", "2026-12-31"))
        #expect(!model.canGoBack)
    }

    @Test func findsTheTopSenders() async throws {
        let api = FakeAPI { request, page in
            guard request.direction == .incoming, request.period == nil else { return MailPage(items: [], totalItems: 0) }
            let mails = (0..<100).map { summary(page * 100 + $0, from: $0 < 60 ? "News@Example.org" : $0 < 90 ? "b@example.org" : "\($0)@example.org") }
            return MailPage(items: mails, totalItems: 160_000)
        }
        let model = OverviewModel(api: api, store: nil)
        await model.load(now: morning)
        let top = try #require(model.topSenders)
        #expect(top.sample == 1000)
        #expect(top.senders.count == 5)
        #expect(top.senders.prefix(3).map(\.address) == ["news@example.org", "b@example.org", "90@example.org"])
        #expect(top.senders[0].count == 600)
        let searches = await api.searches.count
        await model.load(now: morning.addingTimeInterval(3600))
        #expect(await api.searches.count == searches + 4)
    }

    /// The overview is the main page, and every visit would be a dozen entries in the server's access log.
    @Test func countsThePresentOncePerHour() async {
        let api = FakeAPI()
        let model = OverviewModel(api: api, store: nil)
        await model.load(now: morning)
        let searches = await api.searches.count
        await model.load(now: morning.addingTimeInterval(3000))
        #expect(await api.searches.count == searches)
        await model.load(everything: true, now: morning.addingTimeInterval(3000))
        #expect(await api.searches.count == searches * 2)
    }

    @Test func keepsOldNumbersWhenTheServerIsAway() async {
        let api = FakeAPI()
        let model = OverviewModel(api: api, store: nil)
        await model.load(now: morning)
        await model.loadBars(now: morning, today: today)
        await api.setAnswer { _, _ throws(ArchiveError) in throw .unreachable }
        await model.load(everything: true, now: morning.addingTimeInterval(60))
        await model.loadBars(now: morning.addingTimeInterval(60), today: today)
        #expect(model.overview != nil)
        #expect(model.bar(for: model.periods[0]) != nil)
        #expect(model.error == .unreachable)
        // The numbers are fresh enough, but the user was told that something is wrong.
        await api.setAnswer { _, _ throws(ArchiveError) in MailPage(items: [], totalItems: 0) }
        await model.load(now: morning.addingTimeInterval(120))
        #expect(model.error == nil)
    }

    @Test func triesAgainOnlyWhatFailed() async {
        let api = FakeAPI()
        let model = OverviewModel(api: api, store: nil)
        await model.load(now: morning)
        await api.setAnswer { _, _ throws(ArchiveError) in throw .timedOut }
        await model.loadBars(now: morning, today: today)
        #expect(model.error == .timedOut)
        await api.setAnswer { _, _ throws(ArchiveError) in MailPage(items: [], totalItems: 0) }
        let searches = await api.searches.count
        await model.retry(now: morning, today: today)
        #expect(model.error == nil)
        #expect(await api.searches.count == searches + 24)
        await model.retry(now: morning, today: today)
        #expect(await api.searches.count == searches + 24)
    }

    @Test func remembersTheNumbers() async {
        let store = OfflineStore(directory: URL.temporaryDirectory.appending(path: UUID().uuidString))
        let first = OverviewModel(api: FakeAPI(), store: store)
        await first.load(now: morning)
        await first.loadBars(now: morning, today: today)
        let api = FakeAPI()
        let second = OverviewModel(api: api, store: store)
        await second.load(now: morning.addingTimeInterval(60))
        await second.loadBars(now: morning.addingTimeInterval(60), today: today)
        #expect(second.overview?.accounts.map(\.id) == [1, 2])
        #expect(await api.searches.isEmpty)
        await store.removeAll()
    }
}

struct AccountTests {
    @Test func noticesLateAccounts() throws {
        func account(_ hours: Double, isEnabled: Bool = true, provider: String = "IMAP") -> MailAccount {
            var account = MailAccount(id: 1, name: "", emailAddress: "", isEnabled: isEnabled, lastSync: .now.addingTimeInterval(-hours * 3600))
            account.provider = provider
            return account
        }
        #expect(!account(23).isLate())
        #expect(account(25).isLate())
        #expect(!account(25, isEnabled: false).isLate())
        #expect(!account(25, provider: "IMPORT").isLate())
        // Never fetched, which the list says anyway.
        #expect(!MailAccount(id: 1, name: "", emailAddress: "", lastSync: Date(timeIntervalSince1970: 0)).isLate())
    }

    @Test func databaseSizeIsOnlyForAdmins() throws {
        let stats: ArchiveStats = try decodedFixture("stats.json")
        #expect(stats.databaseBytes == nil)
        let admin = try ArchiveJSON.decoder.decode(ArchiveStats.self, from: Data(#"{"emails":1,"attachments":0,"databaseSizeInMB":"5432.5"}"#.utf8))
        #expect(admin.databaseBytes == 5_696_389_120)
    }
}
