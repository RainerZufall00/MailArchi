import Foundation

/// Prepares the HTML of a mail for the web view.
public enum MailHTML {
    /// The complete page to show: the mail with its inline images filled in, and nothing but images allowed
    /// to load from the network.
    /// - Parameter width: for a web view that fills the screen. The mail gets margins and becomes no wider than this.
    public static func document(for html: String, images: [InlineImage] = [], width: Int? = nil) -> String {
        // A mail with its own colours was made for a light background. A plain one follows the system's appearance.
        let style = isDesigned(html)
            ? "html { background: #fff; color-scheme: light }"
            : ":root { color-scheme: light dark } img { max-width: 100%; height: auto }"
        let screen = width.map {
            "html:root { min-height: 100vh !important; box-sizing: border-box; max-width: \($0)px; margin: 0 auto; padding: 0 16px }"
        }
        // Mails bring their own <html> and <body>. HTML parsers merge those into the ones around them.
        // The app makes the page as high as its content. With "height: 100%" and a padding, which many newsletters have,
        // the content would then be higher than the page again, and so on forever.
        return """
            <!DOCTYPE html>
            <html><head>
            <meta charset="utf-8">
            <meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src http: https: data:; \
            style-src 'unsafe-inline'; font-src data:; form-action 'none'">
            <meta name="viewport" content="width=device-width">
            <style>
            body { margin: 0; font: -apple-system-body; overflow-wrap: break-word; -webkit-text-size-adjust: 100% }
            html:root, html:root body { height: auto !important; min-height: 0 !important }
            \(style)
            \(screen ?? "")
            </style>
            </head><body>
            \(fillIn(images, into: html))
            </body></html>
            """
    }

    /// The complete page for a PDF or a printer: `fields` as a table, then the mail. Always for white paper.
    public static func printout(of mail: MailDetail, fields: [(name: String, value: String)], images: [InlineImage] = []) -> String {
        let rows = fields.filter { !$0.value.isEmpty }
            .map { "<tr><th>\(escaped($0.name))</th><td>\(escaped($0.value))</td></tr>" }
        // Paper usually gets no backgrounds. White text on a dark one would disappear.
        // The mail's own styles come later in the page. Without `!important`, they would also change this part.
        let head = """
            <style>
            html { -webkit-print-color-adjust: exact }
            img { max-width: 100%; height: auto }
            #mailarchi, #mailarchi * { all: revert; color: #000 !important; background: none !important; \
            font-family: -apple-system, sans-serif !important; text-align: left !important }
            #mailarchi { border-bottom: 1px solid #999 !important; margin: 0 0 16px !important; padding: 0 0 12px !important }
            #mailarchi h1 { font-size: 20px !important; margin: 0 0 10px !important }
            #mailarchi th, #mailarchi td { font-size: 13px !important; padding: 1px 12px 1px 0 !important; vertical-align: top !important }
            #mailarchi th { font-weight: normal !important; color: #666 !important; white-space: nowrap !important }
            </style>
            <div id="mailarchi"><h1>\(escaped(mail.subject))</h1><table>\(rows.joined())</table></div>
            """
        return document(for: head + body(of: mail), images: images)
    }

    /// The mail as HTML, also if it is plain text.
    public static func body(of mail: MailDetail) -> String {
        mail.html ?? "<div style=\"white-space: pre-wrap\">\(escaped(mail.text))</div>"
    }

    private static func escaped(_ text: String) -> String {
        [("&", "&amp;"), ("<", "&lt;"), (">", "&gt;"), ("\"", "&quot;")].reduce(text) { text, sign in
            text.replacingOccurrences(of: sign.0, with: sign.1)
        }
    }

    /// The images the HTML refers to but doesn't contain, as content IDs.
    public static func contentIDs(in html: String) -> Set<String> {
        Set(html.matches(of: reference).map { decoded($0.1) })
    }

    /// Whether the mail sets colours of its own.
    public static func isDesigned(_ html: String) -> Bool {
        html.firstMatch(of: #/bgcolor|background|(?:^|[^-\w])color\s*[:=]/#.ignoresCase()) != nil
    }

    private static var reference: Regex<(Substring, Substring)> {
        #/cid:([^"'\s)>]+)/#.ignoresCase()
    }

    private static func decoded(_ contentID: Substring) -> String {
        contentID.removingPercentEncoding ?? String(contentID)
    }

    private static func fillIn(_ images: [InlineImage], into html: String) -> String {
        let images = Dictionary(images.map { ($0.contentID, $0) }) { first, _ in first }
        return html.replacing(reference) { match in
            guard let image = images[decoded(match.1)] else { return String(match.0) }
            return "data:\(image.contentType);base64,\(image.data.base64EncodedString())"
        }
    }
}

extension MailDetail {
    /// The HTML body, if the mail has one.
    public var html: String? {
        htmlBody.flatMap { $0.allSatisfy(\.isWhitespace) ? nil : $0 }
    }

    public var text: String {
        (textBody ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Whether the mail file has to be loaded to show all images.
    public var needsInlineImages: Bool {
        !attachments.isEmpty && !MailHTML.contentIDs(in: html ?? "").isEmpty
    }

    /// Roughly how big the mail file is. It always contains every attachment, in base64.
    public var estimatedMessageSize: Int {
        attachments.reduce(0) { $0 + $1.size } * 137 / 100
    }

    /// The images from a mail file that the HTML of this mail uses.
    public func inlineImages(from message: Data) -> [InlineImage] {
        let used = MailHTML.contentIDs(in: html ?? "")
        return MIMEReader.inlineImages(in: message).filter { used.contains($0.contentID) }
    }

    /// The attachments worth listing: without the images already shown in the text. The API doesn't mark
    /// them, so they are recognised by type and size.
    public func attachments(notIn images: [InlineImage]) -> [MailAttachment] {
        attachments.filter { attachment in
            !images.contains { $0.data.count == attachment.size && attachment.contentType.hasPrefix("image/") }
        }
    }
}
