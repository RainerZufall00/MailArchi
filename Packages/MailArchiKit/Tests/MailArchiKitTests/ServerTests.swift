import Foundation
import Testing
@testable import MailArchiKit
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct ServerAddressTests {
    @Test(arguments: [
        ("archiv.example.org", "https://archiv.example.org"),
        (" https://archiv.example.org/ ", "https://archiv.example.org"),
        ("https://example.org/mail/", "https://example.org/mail"),
        ("https://archiv.example.org/Emails/Details/7?x=1#oben", "https://archiv.example.org"),
        ("https://archiv.example.org/api/v1/accounts", "https://archiv.example.org"),
        ("https://archiv.example.org/MailAccounts/Create", "https://archiv.example.org"),
        ("HTTPS://archiv.example.org:8443", "https://archiv.example.org:8443"),
        ("192.168.1.5:5000", "http://192.168.1.5:5000"),
        ("http://nas.local", "http://nas.local"),
        ("nas:5000", "http://nas:5000"),
        ("https://user:pass@example.org", "https://example.org")
    ])
    func cleansUp(input: String, url: String) throws {
        #expect(try ServerAddress(input).url.absoluteString == url)
    }

    @Test(arguments: ["http://archiv.example.org", "http://8.8.8.8", "http://172.32.0.1"])
    func refusesUnencryptedConnectionsToTheInternet(input: String) {
        #expect(throws: ServerAddress.Problem.needsHTTPS) { try ServerAddress(input) }
    }

    @Test(arguments: ["", "  ", "mein archiv", "ftp://example.org", "https://"])
    func refusesNonsense(input: String) {
        #expect(throws: ServerAddress.Problem.invalid) { try ServerAddress(input) }
    }

    @Test(arguments: ["10.0.0.1", "172.16.0.1", "127.0.0.1", "nas.fritz.box", "[fe80::1]", "[fd00::1]", "localhost"])
    func knowsLocalHosts(host: String) {
        #expect(ServerAddress.isLocal(host: host))
    }

    @Test(arguments: ["example.org", "192.169.1.1", "[2001:db8::1]", "local.example.org"])
    func knowsPublicHosts(host: String) {
        #expect(!ServerAddress.isLocal(host: host))
    }

    @Test func linksToTheWebInterface() throws {
        let address = try ServerAddress("https://example.org/mail")
        #expect(address.webPage(ofMail: 7).absoluteString == "https://example.org/mail/Emails/Details/7")
        #expect(address.webPage(ofAccount: 3).absoluteString == "https://example.org/mail/MailAccounts/Details/3")
        #expect(address.accountsPage.absoluteString == "https://example.org/mail/MailAccounts")
        #expect(address.newAccountPage.absoluteString == "https://example.org/mail/MailAccounts/Create")
    }
}

/// Answers requests without a network.
private final class StubProtocol: URLProtocol {
    struct Answer { var status = 200; var headers: [String: String] = [:]; var body = "" }
    nonisolated(unsafe) static var answer: (URLRequest) -> Answer = { _ in Answer() }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url else { return }
        let answer = Self.answer(request)
        let response = HTTPURLResponse(url: url, statusCode: answer.status, httpVersion: nil, headerFields: answer.headers)
        client?.urlProtocol(self, didReceive: response!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(answer.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

@Suite(.serialized)
struct ArchiveClientTests {
    private func client(headers: [ExtraHeader] = [], _ answer: @escaping (URLRequest) -> StubProtocol.Answer) throws -> ArchiveClient {
        StubProtocol.answer = answer
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        return ArchiveClient(address: try ServerAddress("https://archiv.example.org"), key: "ma_test", headers: headers,
                             configuration: configuration)
    }

    @Test func sendsTheKey() async throws {
        let client = try client { request in
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer ma_test")
            #expect(request.url?.path == "/api/v1/accounts")
            return .init(body: "[]")
        }
        #expect(try await client.accounts().isEmpty)
    }

    @Test func sendsHeadersForALoginInFrontOfTheServer() async throws {
        let header = try #require(ExtraHeader(name: " CF-Access-Client-Id ", value: "abc.access\n"))
        let client = try client(headers: [header]) { request in
            #expect(request.value(forHTTPHeaderField: "CF-Access-Client-Id") == "abc.access")
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer ma_test")
            return .init(body: "[]")
        }
        #expect(try await client.accounts().isEmpty)
    }

    @Test(arguments: [("", "x"), ("X-Token", " "), ("X Token", "x"), ("X-Token:", "x"), ("X-Token", "a\r\nHost: b"),
                      ("authorization", "Basic x"), ("Host", "example.org")])
    func refusesHeadersThatWouldBreakRequests(name: String, value: String) {
        #expect(ExtraHeader(name: name, value: value) == nil)
    }

    @Test(arguments: [
        (401, ArchiveError.keyRejected), (403, .notTheArchive), (302, .notTheArchive), (404, .apiDisabled),
        (429, .tooManyRequests(retryAfter: 17)), (500, .serverFailed(status: 500))
    ])
    func explainsStatusCodes(status: Int, error: ArchiveError) async throws {
        let client = try client { _ in .init(status: status, headers: ["Retry-After": "17"]) }
        await #expect(throws: error) { try await client.accounts() }
    }

    @Test func recognisesLoginPages() async throws {
        let client = try client { _ in .init(body: "<!DOCTYPE html><title>Login</title>") }
        await #expect(throws: ArchiveError.notTheArchive) { try await client.accounts() }
    }

    @Test func tellsAMissingMailFromADisabledAPI() async throws {
        let withAPI = try client { .init(status: $0.url?.path.hasSuffix("accounts") == true ? 200 : 404, body: "[]") }
        await #expect(throws: ArchiveError.mailGone) { try await withAPI.mail(7) }
        let withoutAPI = try client { _ in .init(status: 404) }
        await #expect(throws: ArchiveError.apiDisabled) { try await withoutAPI.mail(7) }
    }

    @Test func forbiddenDownload() async throws {
        let client = try client { _ in .init(status: 403) }
        await #expect(throws: ArchiveError.downloadsDisabled) { try await client.attachment(1, of: 7) }
    }

    @Test func neverAsksForEverythingByAccident() async throws {
        let client = try client { _ in
            Issue.record("There should be no request")
            return .init()
        }
        #expect(try await client.search(SearchRequest(text: "???"), page: 1, pageSize: 50).items.isEmpty)
    }

    @Test(arguments: [
        (URLError.Code.appTransportSecurityRequiresSecureConnection, ArchiveError.insecureConnection),
        (.serverCertificateUntrusted, .insecureConnection), (.notConnectedToInternet, .unreachable), (.timedOut, .timedOut)
    ])
    func explainsConnectionProblems(code: URLError.Code, error: ArchiveError) {
        #expect(ArchiveClient.reason(for: URLError(code)) == error)
    }
}

/// Runs against a local Mail-Archiver with the mails from tools/fixtures, see tools/fixtures/README.md.
/// Skipped everywhere else.
struct LiveServerTests {
    private static let environment = ProcessInfo.processInfo.environment
    private static var isAvailable: Bool { environment["MAILARCHI_TEST_SERVER"] != nil }

    private func client() throws -> ArchiveClient {
        ArchiveClient(address: try ServerAddress(Self.environment["MAILARCHI_TEST_SERVER"] ?? ""),
                      key: Self.environment["MAILARCHI_TEST_KEY"] ?? "")
    }

    /// With its type written down, because the compiler takes too long to find out.
    private static let searches: [(SearchRequest, [String])] = [
        (SearchRequest(text: "AW:Rechnung"), ["AW:Rechnung 2019-118"]),
        (SearchRequest(text: "subject:AW:Rechnung"), ["AW:Rechnung 2019-118"]),
        (SearchRequest(text: "Foo(Bar)"), ["Bericht R&D"]),
        (SearchRequest(text: #""Termin 10:30""#), ["Bericht R&D"]),
        (SearchRequest(text: "https://example.org/bericht"), ["Bericht R&D"]),
        (SearchRequest(text: "'Bericht' <labor@example.com>"), ["Bericht R&D"]),
        (SearchRequest(text: "Rechnung", sender: "hellstrom", period: period("2025-08-01", "2025-08-31")), ["Ihre Rechnung für August"]),
        (SearchRequest(period: period("2025-07-01", "2025-07-01")), [""]),
        (SearchRequest(subject: "AW:Rechnung"), ["AW:Rechnung 2019-118"]),
        (SearchRequest(subject: "Bericht R&D"), ["Bericht R&D"]),
        (SearchRequest(subject: "Wochenende am See"), ["Re: Wochenende am See", "Wochenende am See"]),
        (SearchRequest(folder: "Rechnungen"), ["Ihre Rechnung für August", "Rechnung Fahrradinspektion", "Ihre Rechnungen für Juli"]),
        (SearchRequest(direction: .outgoing), ["Re: Wochenende am See"]),
        (SearchRequest(text: "???"), [])
    ]

    @Test(.enabled(if: isAvailable), arguments: searches)
    func finds(request: SearchRequest, subjects: [String]) async throws {
        #expect(try await client().search(request, page: 1, pageSize: 50).items.map(\.subject) == subjects)
    }

    @Test(.enabled(if: isAvailable)) func findsShortWords() async throws {
        // "R" and "D" also start other words, so there are more hits than this one.
        let found = try await client().search(SearchRequest(text: "R&D"), page: 1, pageSize: 50)
        #expect(found.items.contains { $0.subject == "Bericht R&D" })
    }

    @Test(.enabled(if: isAvailable)) func loadsMailsAndAttachments() async throws {
        let client = try client()
        let found = try await client.search(SearchRequest(text: "August", sender: "hellstrom"), page: 1, pageSize: 1)
        let mail = try await client.mail(try #require(found.items.first).id)
        let images = mail.inlineImages(from: try await client.message(mail.id, original: false))
        let attachment = try #require(mail.attachments(notIn: images).first)
        #expect(try await client.attachment(attachment.id, of: mail.id).starts(with: Data("%PDF".utf8)))
        await #expect(throws: ArchiveError.mailGone) { try await client.mail(999_999) }
    }

    /// Why both are offered: neither search finds what the other one does.
    @Test(.enabled(if: isAvailable), arguments: [("petra", 0, 1), ("hellstrom", 2, 0)])
    func searchesNamesAndAddressesApart(name: String, fromAddress: Int, inText: Int) async throws {
        let request = SearchRequest(sender: name)
        #expect(try await client().count(request) == fromAddress)
        #expect(try await client().count(try #require(request.withSenderAsWord)) == inText)
    }

    @Test(.enabled(if: isAvailable), arguments: [
        (MailOrder.oldest, "Der Garten im März"), (.sender, "Re: Wochenende am See"), (.subject, "")
    ])
    func sorts(order: MailOrder, first: String) async throws {
        #expect(try await client().search(SearchRequest(order: order), page: 1, pageSize: 1).items.first?.subject == first)
    }

    @Test(.enabled(if: isAvailable)) func readsInvoices() async throws {
        let client = try client()
        let found = try await client.search(SearchRequest(folder: "Werkstatt"), page: 1, pageSize: 1)
        let mail = try await client.mail(try #require(found.items.first).id)
        let invoice = try #require(mail.attachments.first { $0.fileName == "xrechnung.xml" })
        let other = try #require(mail.attachments.first { $0.fileName == "notizen.xml" })
        #expect(try await client.invoice(invoice.id, of: mail.id).starts(with: Data("%PDF".utf8)))
        await #expect(throws: ArchiveError.mailGone) { try await client.invoice(other.id, of: mail.id) }
    }

    @Test(.enabled(if: isAvailable)) @MainActor func countsTheOverview() async throws {
        let model = OverviewModel(api: try client(), store: nil)
        await model.load()
        await model.loadBars(today: wallClock("2025-12-23"))
        let overview = try #require(model.overview)
        #expect(overview.outgoing == 1)
        #expect(overview.oldest == wallClock("2025-03-03").date)
        #expect(model.topSenders?.sample == overview.incoming)
        #expect(model.periods.compactMap(model.bar).map(\.total).reduce(0, +) == overview.stats.emails)
        #expect(!model.canGoBack)
    }

    @Test(.enabled(if: isAvailable)) func rejectsWrongKeys() async throws {
        let client = ArchiveClient(address: try client().address, key: "ma_falsch")
        await #expect(throws: ArchiveError.keyRejected) { try await client.accounts() }
    }
}
