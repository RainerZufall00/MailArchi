import Foundation
import Testing
@testable import MailArchiKit

/// Answers recorded from a real server, see tools/fixtures.
func fixture(_ name: String) throws -> Data {
    let url = try #require(Bundle.module.url(forResource: "Fixtures/\(name)", withExtension: nil))
    return try Data(contentsOf: url)
}

func decodedFixture<Value: Decodable>(_ name: String) throws -> Value {
    try ArchiveJSON.decoder.decode(Value.self, from: fixture(name))
}

/// "2025-07-01" or "2025-07-01T00:30:00"
func wallClock(_ text: String) -> MailDate {
    MailDate(ArchiveJSON.date(from: text.count == 10 ? text + "T00:00:00" : text)!)
}

func period(_ start: String?, _ end: String?) -> Period {
    Period(start: start.map { wallClock($0).date }, end: end.map { wallClock($0).date })
}

/// Counts what it is asked and answers from closures.
actor FakeAPI: ArchiveAPI {
    private(set) var searches: [SearchRequest] = []
    var answer: @Sendable (SearchRequest, Int) throws(ArchiveError) -> MailPage

    /// The mail and its file. Nil answers with `failure`.
    var stored: (mail: MailDetail, message: Data)?
    var failure = ArchiveError.mailGone
    private(set) var messageRequests: [Bool] = []
    private var whileLoadingMessage: (@Sendable () async -> Void)?
    func whileLoadingMessage(_ check: @escaping @Sendable () async -> Void) { whileLoadingMessage = check }

    func setMail(_ mail: MailDetail?, message: Data = Data(), failure: ArchiveError = .mailGone) {
        stored = mail.map { ($0, message) }
        self.failure = failure
    }

    init(answer: @escaping @Sendable (SearchRequest, Int) throws(ArchiveError) -> MailPage = { _, _ in MailPage(items: [], totalItems: 0) }) {
        self.answer = answer
    }

    func setAnswer(_ answer: @escaping @Sendable (SearchRequest, Int) throws(ArchiveError) -> MailPage) {
        self.answer = answer
    }

    func search(_ request: SearchRequest, page: Int, pageSize: Int) async throws(ArchiveError) -> MailPage {
        searches.append(request)
        return try answer(request, page)
    }

    func accounts() async throws(ArchiveError) -> [MailAccount] {
        [1, 2].map { MailAccount(id: $0, name: "Konto \($0)", emailAddress: "\($0)@example.org", lastSync: .now) }
    }
    func folders(of accountId: Int) async throws(ArchiveError) -> [FolderNode] { [] }
    func stats() async throws(ArchiveError) -> ArchiveStats { ArchiveStats(emails: 100, attachments: 7) }
    func mail(_ id: Int) async throws(ArchiveError) -> MailDetail {
        guard let stored else { throw failure }
        return stored.mail
    }
    /// What every attachment contains. Nil if downloads are blocked.
    var file: Data?
    func setFile(_ file: Data?) { self.file = file }
    func attachment(_ attachmentId: Int, of mailId: Int) async throws(ArchiveError) -> Data {
        guard let file else { throw .downloadsDisabled }
        return file
    }
    /// Nil if the attachment is no e-invoice.
    var invoice: Data?
    private(set) var invoiceRequests = 0
    func setInvoice(_ invoice: Data?) { self.invoice = invoice }
    func invoice(_ attachmentId: Int, of mailId: Int) async throws(ArchiveError) -> Data {
        invoiceRequests += 1
        guard let invoice else { throw .mailGone }
        return invoice
    }
    func message(_ id: Int, original: Bool) async throws(ArchiveError) -> Data {
        messageRequests.append(original)
        await whileLoadingMessage?()
        guard let stored, !stored.message.isEmpty else { throw .downloadsDisabled }
        return stored.message
    }
}

func summary(_ id: Int, sent: String = "2025-07-01", from: String = "a@example.org") -> MailSummary {
    MailSummary(id: id, accountId: 1, subject: "Mail \(id)", from: from, to: "jo@example.org",
                sentDate: wallClock(sent), folderName: "INBOX")
}
