import Foundation
import Testing
@testable import MailArchiKit

struct DemoTests {
    private let demo = DemoArchive(language: .german, now: wallClock("2026-12-23T18:00:00"))

    @Test func searchesLikeTheServer() {
        let request = SearchRequest(text: "Rechnung", sender: "hellstrom", period: period("2026-06-01", "2026-08-31"))
        let found = demo.search(request, page: 1, pageSize: 50)
        #expect(found.totalItems == 3)
        #expect(demo.search(SearchRequest(folder: "Rechnungen"), page: 1, pageSize: 1).totalItems
            == demo.folders(of: 1).first { $0.name == "Rechnungen" }?.countIncludingChildren)
        #expect(demo.search(SearchRequest(text: "Vodafone"), page: 1, pageSize: 1).items.isEmpty)
    }

    @Test func hasMailsForEveryMonthButNoneFromTheFuture() {
        for month in OverviewModel.lastMonths(until: wallClock("2026-12-23")) {
            #expect(demo.search(SearchRequest(period: Period(.month, around: month)), page: 1, pageSize: 1).totalItems > 0)
        }
        let early = DemoArchive(language: .german, now: wallClock("2026-12-23T00:05:00"))
        #expect(early.search(SearchRequest(), page: 1, pageSize: 1).items[0].sentDate < wallClock("2026-12-23T00:05:00"))
    }

    @Test func foldersStartWithTheInbox() {
        #expect(demo.folders(of: 1).map(\.name) == ["INBOX", "Familie", "Gesendet", "Rechnungen", "Reisen", "Schule"])
    }

    @Test func isTheSameInBothLanguages() {
        let english = DemoArchive(language: .english, now: wallClock("2026-12-23T18:00:00"))
        #expect(english.stats() == demo.stats())
        #expect(english.folders(of: 1).map(\.name) == ["INBOX", "Family", "Invoices", "School", "Sent", "Travel"])
        for (german, translated) in [("Rechnung", "invoice"), ("Garantie", "warranty")] {
            let found = english.search(SearchRequest(text: translated), page: 1, pageSize: 1).totalItems
            #expect(found > 0)
            #expect(found == demo.search(SearchRequest(text: german), page: 1, pageSize: 1).totalItems)
        }
        let sent = SearchRequest(direction: .outgoing)
        #expect(english.search(sent, page: 1, pageSize: 1).totalItems == demo.search(sent, page: 1, pageSize: 1).totalItems)
    }

    @Test func invoiceShowsItsLogo() throws {
        let invoice = try #require(demo.search(SearchRequest(sender: "hellstrom"), page: 1, pageSize: 1).items.first)
        let mail = try demo.mail(invoice.id)
        let images = mail.inlineImages(from: try demo.message(mail.id, original: false))
        #expect(images.count == 1)
        #expect(mail.attachments(notIn: images).map(\.fileName) == ["Rechnung.pdf"])
    }

    /// Preview shows an empty page if a keyword sticks to the next one or the table points to the wrong places.
    @Test(arguments: DemoArchive.Language.allCases)
    func attachmentIsAValidPDF(language: DemoArchive.Language) throws {
        let file = String(decoding: DemoMails.pdf(in: language), as: UTF8.self)
        #expect(file.contains("\nendstream\nendobj\n"))
        let offsets = file.matches(of: /(\d{10}) 00000 n/).compactMap { Int($0.output.1) }
        #expect(offsets.count == 5)
        for (index, offset) in offsets.enumerated() {
            #expect(file.utf8.dropFirst(offset).starts(with: "\(index + 1) 0 obj\n".utf8))
        }
    }
}
