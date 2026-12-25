import Foundation
import Testing
@testable import MailArchiKit

struct ModelTests {
    @Test func readsAccounts() throws {
        let accounts: [MailAccount] = try decodedFixture("accounts.json")
        #expect(accounts.map(\.name) == ["Privat"])
        #expect(accounts[0].lastSynced != nil)
    }

    @Test func neverSyncedIsNotAnActualDate() throws {
        let json = #"{"id":1,"name":"","emailAddress":"","isEnabled":true,"lastSync":"1970-01-01T00:00:00"}"#
        #expect(try ArchiveJSON.decoder.decode(MailAccount.self, from: Data(json.utf8)).lastSynced == nil)
    }

    @Test func folderCountsIncludeSubfolders() throws {
        let folders: [FolderNode] = try decodedFixture("folders.json")
        let invoices = try #require(folders.first { $0.name == "Rechnungen" })
        #expect(invoices.totalCount == 1)
        #expect(invoices.countIncludingChildren == 3)
    }

    @Test func foldersUnfoldOneLevelAtATime() {
        let tree = [
            FolderNode(name: "A", fullPath: "A", totalCount: 0, children: [
                FolderNode(name: "B", fullPath: "A/B", totalCount: 0, children: [
                    FolderNode(name: "C", fullPath: "A/B/C", totalCount: 0),
                ]),
            ]),
            FolderNode(name: "D", fullPath: "D", totalCount: 0),
        ]
        func lines(_ unfolded: Set<String>) -> [String] {
            tree.rows(unfolded: unfolded).map { "\($0.depth) \($0.id)" }
        }
        #expect(lines([]) == ["0 A", "0 D"])
        #expect(lines(["A"]) == ["0 A", "1 A/B", "0 D"])
        #expect(lines(["A", "A/B"]) == ["0 A", "1 A/B", "2 A/B/C", "0 D"])
        // Nothing hangs in the air when the parent is folded again.
        #expect(lines(["A/B"]) == ["0 A", "0 D"])
    }

    @Test func showsTheServersLocalTimeUnchanged() throws {
        let page: MailPage = try decodedFixture("search.json")
        // Sent at 22:30 GMT on 30 June, 00:30 on 1 July for the server in Berlin.
        let mail = try #require(page.items.first { $0.subject.isEmpty })
        let parts = MailDate.calendar.dateComponents([.month, .day, .hour, .minute], from: mail.sentDate.date)
        #expect(parts == DateComponents(month: 7, day: 1, hour: 0, minute: 30))
    }

    @Test func nowIsTheUsersWallClock() throws {
        let instant = try Date("2025-06-30T22:30:00Z", strategy: .iso8601)
        let berlin = try #require(TimeZone(identifier: "Europe/Berlin"))
        #expect(MailDate.now(instant, in: berlin) == wallClock("2025-07-01T00:30:00"))
    }

    @Test(arguments: ["2025-07-01T00:30:00.123456", "2025-07-01T00:30:00Z", "2025-07-01T00:30:00+02:00"])
    func toleratesOtherTimeFormats(text: String) {
        #expect(ArchiveJSON.date(from: text) == wallClock("2025-07-01T00:30:00").date)
    }

    @Test func storedMailsReadLikeReceivedOnes() throws {
        let mail: MailDetail = try decodedFixture("mail-html.json")
        #expect(try ArchiveJSON.decoder.decode(MailDetail.self, from: ArchiveJSON.encoder.encode(mail)) == mail)
    }

    @Test func linksLeadBackToTheirPlace() throws {
        #expect(AppLink.allCases.compactMap { AppLink($0.url) } == AppLink.allCases)
        #expect(AppLink(try #require(URL(string: "https://search"))) == nil)
        #expect(AppLink(try #require(URL(string: "mailarchi://delete"))) == nil)
    }

    @Test func correspondentOfSentMailIsTheRecipient() {
        var mail = summary(1)
        #expect(mail.correspondent == "a@example.org")
        mail.isOutgoing = true
        mail.to = "petra@mailbox.example, paul@example.org"
        #expect(mail.correspondent == "petra@mailbox.example")
    }

    @Test(arguments: [
        ("rechnung@hellstrom.example", "HE"), ("news@mail.deutsche-bahn.example", "DB"),
        ("petra.mustermann@gmx.example", "PM"), ("petra77@web.example", "PE"), ("", "?"), ("123@456", "?")
    ])
    func monogramLetters(address: String, letters: String) {
        #expect(Monogram(address: address).letters == letters)
    }

    @Test func monogramColorBelongsToTheCompany() {
        let first = Monogram(address: "rechnung@hellstrom.example")
        #expect(first.colorIndex == Monogram(address: "service@hellstrom.example").colorIndex)
        // Fixed, because Swift's own hash values change with every launch.
        #expect(first.colorIndex == 1)
    }
}
