import Foundation

/// An image that belongs into the text of a mail, not into its list of attachments.
public struct InlineImage: Codable, Hashable, Sendable {
    /// What the HTML refers to as `cid:…`.
    public var contentID: String
    public var contentType: String
    public var data: Data

    public init(contentID: String, contentType: String, data: Data) {
        self.contentID = contentID
        self.contentType = contentType
        self.data = data
    }
}

/// Finds inline images in a mail file.
///
/// The API's attachment list doesn't say which image belongs where, only the `.eml` does. This is no
/// general MIME parser: the server always builds the file the same way (`multipart` parts, images in
/// base64), and that is all this reads.
enum MIMEReader {
    static func inlineImages(in message: Data) -> [InlineImage] {
        images(in: message, depth: 0)
    }

    private static func images(in part: Data, depth: Int) -> [InlineImage] {
        // Real mails nest three or four levels deep. The limit stops a crafted one from exhausting the stack.
        guard depth < 20, let (headers, body) = split(part) else { return [] }
        let contentType = headers["content-type"] ?? "text/plain"

        if contentType.lowercased().hasPrefix("multipart/") {
            guard let match = contentType.firstMatch(of: #/boundary=(?:"([^"]+)"|([^\s;]+))/#.ignoresCase()) else { return [] }
            return parts(of: body, boundary: String(match.1 ?? match.2 ?? ""))
                .flatMap { images(in: $0, depth: depth + 1) }
        }
        guard let kind = contentType.lowercased().prefixMatch(of: #/image\/[a-z0-9.+-]+/#),
              let contentID = headers["content-id"]?.trimmingCharacters(in: CharacterSet(charactersIn: "<> ")),
              !contentID.isEmpty,
              headers["content-transfer-encoding"]?.lowercased() == "base64",
              let data = Data(base64Encoded: body, options: .ignoreUnknownCharacters) else { return [] }
        return [InlineImage(contentID: contentID, contentType: String(kind.0), data: data)]
    }

    /// Separates the headers from the body at the first empty line.
    private static func split(_ part: Data) -> (headers: [String: String], body: Data)? {
        let ends = ["\r\n\r\n", "\n\n"].compactMap { part.range(of: Data($0.utf8)) }
        guard let end = ends.min(by: { $0.lowerBound < $1.lowerBound }) else { return nil }
        let text = String(decoding: part[..<end.lowerBound], as: UTF8.self)
            .replacing("\r\n", with: "\n")
            // Long headers continue on lines that start with a space or tab.
            .replacing(#/\n[ \t]+/#, with: " ")
        var headers: [String: String] = [:]
        for line in text.split(separator: "\n") {
            guard let colon = line.firstIndex(of: ":") else { continue }
            headers[line[..<colon].lowercased()] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        }
        return (headers, part[end.upperBound...])
    }

    private static func parts(of body: Data, boundary: String) -> [Data] {
        guard !boundary.isEmpty else { return [] }
        let delimiter = Data("--\(boundary)".utf8)
        var parts: [Data] = []
        var partStart: Data.Index?
        var position = body.startIndex
        while let match = body.range(of: delimiter, in: position..<body.endIndex) {
            position = match.upperBound
            // Only counts at the start of a line.
            guard match.lowerBound == body.startIndex || body[match.lowerBound - 1] == UInt8(ascii: "\n") else { continue }
            if let partStart, partStart <= match.lowerBound { parts.append(body[partStart..<match.lowerBound]) }
            guard let lineEnd = body[match.upperBound...].firstIndex(of: UInt8(ascii: "\n")) else { break }
            partStart = lineEnd + 1
        }
        return parts
    }
}
