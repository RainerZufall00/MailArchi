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
}

@MainActor
struct OverviewTests {
    private let today = wallClock("2026-12-23")

    @Test func countsTwelveMonths() async throws {
        let api = FakeAPI { request, _ in MailPage(items: [], totalItems: request.direction == .outgoing ? 30 : 5) }
        let model = OverviewModel(api: api, store: nil)
        await model.load(today: today)
        let overview = try #require(model.overview)
        #expect(overview.months.count == 12)
        #expect(overview.months.first?.period == period("2026-01-01", "2026-01-31"))
        #expect(overview.months.last?.period == period("2026-12-01", "2026-12-31"))
        #expect(overview.incoming == 70)
        #expect(overview.accounts.map(\.count) == [5, 5])
        // Sent mails, two accounts, twelve months. Each one is an entry in the server's access log.
        #expect(await api.searches.count == 15)
    }

    @Test func countsPastMonthsOncePerDay() async throws {
        let api = FakeAPI()
        let model = OverviewModel(api: api, store: nil)
        let morning = Date(timeIntervalSince1970: 1_800_000_000)
        await model.load(now: morning, today: today)
        await model.load(now: morning.addingTimeInterval(3600), today: today)
        #expect(await api.searches.count == 15 + 4)
        await model.load(now: morning.addingTimeInterval(25 * 3600), today: today)
        #expect(await api.searches.count == 15 + 4 + 15)
        await model.load(everything: true, now: morning.addingTimeInterval(26 * 3600), today: today)
        #expect(await api.searches.count == 15 + 4 + 15 + 15)
    }

    @Test func keepsOldNumbersWhenTheServerIsAway() async {
        let api = FakeAPI()
        let model = OverviewModel(api: api, store: nil)
        await model.load(today: today)
        await api.setAnswer { _, _ throws(ArchiveError) in throw .unreachable }
        await model.load(today: today)
        #expect(model.overview != nil)
        #expect(model.error == .unreachable)
    }
}
