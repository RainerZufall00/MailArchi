import Foundation
import Testing
@testable import MailArchiKit

struct MailTests {
    @Test func findsInlineImagesInServerMessage() throws {
        let mail: MailDetail = try decodedFixture("mail-html.json")
        #expect(mail.needsInlineImages)
        let images = mail.inlineImages(from: try fixture("mail-html.eml"))
        #expect(images.map(\.contentID) == ["logo@hellstrom.example"])
        #expect(images[0].contentType == "image/png")
        #expect(images[0].data.starts(with: [0x89, 0x50, 0x4E, 0x47]))
        // The logo is part of the text, only the PDF is an attachment for the reader.
        #expect(mail.attachments(notIn: images).map(\.fileName) == ["Rechnung_2025-08.pdf"])
        #expect(MailHTML.document(for: mail.html ?? "", images: images).contains(#"<img src="data:image/png;base64,iVBOR"#))
    }

    @Test func textMailHasNoHTML() throws {
        let mail: MailDetail = try decodedFixture("mail-text.json")
        #expect(mail.html == nil)
        #expect(!mail.needsInlineImages)
        #expect(mail.text.hasSuffix("10:30 Uhr."))
    }

    @Test func estimatesMessageSize() {
        let mail = MailDetail(summary: summary(1), attachments: [
            MailAttachment(id: 1, fileName: "a", contentType: "application/pdf", size: 3_000_000)
        ])
        #expect(mail.estimatedMessageSize == 4_110_000)
    }

    @Test(arguments: ["", "Subject: x", "Content-Type: multipart/mixed; boundary=\"\"\n\n--\n", "Content-Type: multipart/mixed; boundary=a\n\n--a"])
    func survivesBrokenMessages(text: String) {
        #expect(MIMEReader.inlineImages(in: Data(text.utf8)).isEmpty)
    }

    @Test func survivesEndlessNesting() {
        let layer = "Content-Type: multipart/mixed; boundary=a\n\n--a\n"
        #expect(MIMEReader.inlineImages(in: Data(String(repeating: layer, count: 5000).utf8)).isEmpty)
    }

    @Test func onlyImageTypesReachTheHTML() {
        let message = "Content-Type: text/html\"><script>\nContent-ID: <a>\nContent-Transfer-Encoding: base64\n\nAAAA"
        #expect(MIMEReader.inlineImages(in: Data(message.utf8)).isEmpty)
    }

    @Test func leavesMissingImagesAlone() {
        #expect(MailHTML.document(for: #"<img src="cid:fehlt">"#).contains(#"<img src="cid:fehlt">"#))
    }

    @Test func matchesEncodedContentIDs() {
        #expect(MailHTML.contentIDs(in: #"<img src='CID:a%40b'><td background="cid:c">"#) == ["a@b", "c"])
    }

    @Test(arguments: [
        ("<p>Hallo</p>", false),
        ("<p>Welche Farbe? color</p>", false),
        (#"<body bgcolor="white">"#, true),
        (#"<span style="color:#1F497D">"#, true),
        ("<style>p { background-color: red }</style>", true)
    ])
    func recognisesDesignedMails(html: String, isDesigned: Bool) {
        #expect(MailHTML.isDesigned(html) == isDesigned)
    }

    @Test func isAsHighAsItsContent() {
        let page = MailHTML.document(for: "<style>body { height: 100% !important; padding: 20px }</style>")
        #expect(page.contains("html:root body { height: auto !important"))
        #expect(!page.contains("max-width: 820px"))
    }

    @Test func fillsTheScreen() throws {
        let page = MailHTML.document(for: "<p>Hallo</p>", width: 820)
        // The later one wins.
        let normal = try #require(page.range(of: "min-height: 0 !important")), screen = try #require(page.range(of: "min-height: 100vh !important"))
        #expect(normal.upperBound < screen.lowerBound)
        #expect(page.contains("max-width: 820px"))
    }

    @Test func printsHeaderAndText() throws {
        var mail: MailDetail = try decodedFixture("mail-text.json")
        mail.subject = "Müller & <Söhne>"
        mail.textBody = "a < b\n\"c\""
        let page = MailHTML.printout(of: mail, fields: [("Von", "Jo <jo@example.org>"), ("Kopie", "")])
        #expect(page.contains("<h1>Müller &amp; &lt;Söhne&gt;</h1>"))
        #expect(page.contains("<th>Von</th><td>Jo &lt;jo@example.org&gt;</td>"))
        #expect(!page.contains("Kopie"))
        #expect(page.contains("print-color-adjust: exact"))
        #expect(page.contains("a &lt; b\n&quot;c&quot;</div>"))
    }

    @Test func blocksEverythingButImages() {
        let page = MailHTML.document(for: "<p>Hallo</p>")
        #expect(page.contains("default-src 'none'; img-src http: https: data:"))
        #expect(!page.contains("script-src"))
    }
}

@MainActor
struct MailModelTests {
    private let api = FakeAPI()
    private let store = OfflineStore(directory: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString))

    private func invoice() throws -> MailDetail { try decodedFixture("mail-html.json") }

    @Test func loadsAndStoresMailWithImages() async throws {
        let invoice = try invoice()
        await api.setMail(invoice, message: try fixture("mail-html.eml"))
        let model = MailModel(id: invoice.id, api: api, store: store)
        await model.load()
        #expect(model.mail == invoice)
        #expect(model.images.count == 1)
        #expect(model.imageState == .complete)
        #expect(model.attachments.map(\.fileName) == ["Rechnung_2025-08.pdf"])
        #expect(await store.open(mail: invoice.id)?.images.count == 1)
        await store.removeAll()
    }

    @Test func readsStoredMailWithoutConnection() async throws {
        let invoice = try invoice()
        await store.save(StoredMail(mail: invoice))
        await api.setMail(nil, failure: .unreachable)
        let model = MailModel(id: invoice.id, api: api, store: store)
        await model.load()
        #expect(model.mail == invoice)
        #expect(model.error == nil)
        await store.removeAll()
    }

    @Test(arguments: [(ArchiveError.apiDisabled, true), (.mailGone, false)])
    func forgetsMailOnlyIfItIsReallyGone(failure: ArchiveError, isKept: Bool) async throws {
        let invoice = try invoice()
        await store.save(StoredMail(mail: invoice))
        await api.setMail(nil, failure: failure)
        let model = MailModel(id: invoice.id, api: api, store: store)
        await model.load()
        #expect((model.mail != nil) == isKept)
        #expect((await store.open(mail: invoice.id) != nil) == isKept)
        await store.removeAll()
    }

    /// A logo in the list of attachments that disappears again makes the whole mail jump.
    @Test func listsNoImagesBeforeTheirPlaceIsKnown() async throws {
        let invoice = try invoice()
        await api.setMail(invoice, message: try fixture("mail-html.eml"))
        let model = MailModel(id: invoice.id, api: api, store: store)
        await api.whileLoadingMessage {
            await MainActor.run {
                #expect(model.imageState == .loading)
                #expect(model.attachments.map(\.fileName) == ["Rechnung_2025-08.pdf"])
            }
        }
        await model.load()
        #expect(await api.messageRequests.count == 1)
        await store.removeAll()
    }

    @Test func listsAllAttachmentsIfTheImagesAreMissing() async throws {
        let invoice = try invoice()
        await api.setMail(invoice)
        let model = MailModel(id: invoice.id, api: api, store: store)
        await model.load()
        #expect(model.attachments.count == invoice.attachments.count)
        await store.removeAll()
    }

    @Test func asksBeforeLoadingBigMails() async throws {
        var invoice = try invoice()
        invoice.attachments[1].size = 6_000_000
        await api.setMail(invoice, message: try fixture("mail-html.eml"))
        let model = MailModel(id: invoice.id, api: api, store: store)
        await model.load()
        #expect(model.imageState == .tooBig(bytes: invoice.estimatedMessageSize))
        #expect(await api.messageRequests.isEmpty)
        await model.loadImages()
        #expect(model.images.count == 1)
        await store.removeAll()
    }

    @Test func showsMailEvenIfImagesAreForbidden() async throws {
        await api.setMail(try invoice())
        let model = MailModel(id: 1, api: api, store: store)
        await model.load()
        #expect(model.mail != nil)
        #expect(model.imageState == .failed(.downloadsDisabled))
        await store.removeAll()
    }

    @Test func sharesTheOriginalUnderItsSubject() async throws {
        var mail: MailDetail = try decodedFixture("mail-text.json")
        mail.hasRawMessage = true
        await api.setMail(mail, message: Data("Subject: x".utf8))
        let model = MailModel(id: mail.id, api: api, store: store)
        await model.load()
        #expect(try await model.messageFile().lastPathComponent == "Bericht R&D.eml")
        #expect(try await model.save(pdf: Data("pdf".utf8)).lastPathComponent == "Bericht R&D.pdf")
        #expect(await api.messageRequests == [true])
        await store.removeAll()
    }
}

struct InvoiceTests {
    private let store = OfflineStore(directory: URL.temporaryDirectory.appending(path: UUID().uuidString))
    private let xml = MailAttachment(id: 7, fileName: "Rechnung.XML", contentType: "application/octet-stream", size: 3)

    @Test @MainActor func showsAnInvoiceAsPDF() async throws {
        let api = FakeAPI()
        await api.setInvoice(Data("pdf".utf8))
        await api.setFile(Data("xml".utf8))
        let model = MailModel(id: 1, api: api, store: store)
        let file = try await model.readableFile(for: xml)
        #expect(file.lastPathComponent == "Rechnung.pdf")
        #expect(try Data(contentsOf: file) == Data("pdf".utf8))
        // Kept on the device, and the original is still there for sharing.
        _ = try await model.readableFile(for: xml)
        #expect(await api.invoiceRequests == 1)
        #expect(try await model.file(for: xml).lastPathComponent == "Rechnung.XML")
        await store.removeAll()
    }

    @Test @MainActor func showsOtherFilesAsTheyAre() async throws {
        let api = FakeAPI()
        await api.setFile(Data("xml".utf8))
        let model = MailModel(id: 1, api: api, store: store)
        #expect(try await model.readableFile(for: xml).lastPathComponent == "Rechnung.XML")
        // Asked once. After that, the file is known to be no invoice.
        _ = try await model.readableFile(for: xml)
        #expect(await api.invoiceRequests == 1)
        let picture = MailAttachment(id: 8, fileName: "xml.png", contentType: "image/png", size: 3)
        #expect(try await model.readableFile(for: picture).lastPathComponent == "xml.png")
        #expect(await api.invoiceRequests == 1)
        await store.removeAll()
    }
}

struct PageHeightTests {
    /// Lets a mail and its space react to each other until they come to rest. Returns how often the space changed.
    private func settle(_ page: inout PageHeight, width: Double = 390, content: (Double) -> Double) -> Int {
        for changes in 0..<1000 {
            let height = content(page.value)
            switch page.fit(height, width: width) {
            case .none: return changes
            case .grown: break
            case .mayShrink: if !page.shrink(to: height) { return changes }
            }
        }
        return 1000
    }

    @Test func fitsTheContent() {
        var page = PageHeight()
        #expect(settle(&page) { _ in 812.4 } == 1)
        #expect(page.value == 813)
    }

    /// Mails wider than the screen are scaled down, and rounding adds a little every time.
    @Test func ignoresWhatRoundingLeaves() {
        var page = PageHeight()
        #expect(settle(&page) { max(900, ($0 / 0.62).rounded(.up) * 0.62 + 0.2) } <= 2)
        #expect(page.value <= 902)
    }

    @Test func comesToRestBetweenTwoHeights() {
        var page = PageHeight()
        #expect(settle(&page) { $0 == 600 ? 640 : 600 } < 10)
        #expect(page.value == 640)
    }

    @Test func stopsGrowingWithItsSpace() {
        var page = PageHeight()
        #expect(settle(&page) { $0 + 40 } == 200)
    }

    @Test func keepsItsSpaceWhileThePageLoadsAgain() {
        var page = PageHeight()
        _ = page.fit(900, width: 390)
        page.startOver()
        guard case .mayShrink = page.fit(20, width: 390) else { Issue.record("It should wait"); return }
        #expect(page.value == 900)
        guard case .none = page.fit(900, width: 390) else { Issue.record("Nothing has changed"); return }
    }

    @Test func followsTheWidthOfTheScreen() {
        var page = PageHeight()
        for _ in 0..<10 {
            _ = settle(&page) { _ in 1200 }
            #expect(page.value == 1200)
            _ = settle(&page, width: 844) { _ in 700 }
            #expect(page.value == 700)
        }
    }

    @Test func waitsForAPlaceOnTheScreen() {
        var page = PageHeight()
        guard case .none = page.fit(50_000, width: 0) else { Issue.record("There is no width yet"); return }
        #expect(page.value == 1)
    }
}
