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

    @Test func blocksEverythingButImages() {
        let page = MailHTML.document(for: "<p>Hallo</p>")
        #expect(page.contains("default-src 'none'; img-src http: https: data:"))
        #expect(!page.contains("script-src"))
    }
}
