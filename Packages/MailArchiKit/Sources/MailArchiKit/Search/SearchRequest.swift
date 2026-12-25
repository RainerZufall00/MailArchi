import Foundation

public enum MailDirection: String, Codable, Hashable, Sendable, CaseIterable {
    case incoming, outgoing
}

/// How a list is sorted, if not by the newest mail first.
public enum MailOrder: String, Codable, Hashable, Sendable, CaseIterable {
    case oldest, sender, subject

    /// The server's name for the field. Everything here goes up: the first day, the first letter.
    var field: String {
        switch self {
        case .oldest: "sentDate"
        case .sender: "from"
        case .subject: "subject"
        }
    }
}

/// One search: the text and all filters. An empty request lists the newest mails.
public struct SearchRequest: Codable, Hashable, Sendable {
    /// What the user typed. May contain `from:`, `to:`, `subject:` and `body:`.
    public var text: String
    /// Part of the sender's address.
    public var sender: String?
    /// Part of the subject, exactly as it is written.
    public var subject: String?
    public var period: Period?
    public var accountId: Int?
    /// Full path of a folder. The server includes its subfolders.
    public var folder: String?
    public var direction: MailDirection?
    /// Nil starts with the newest mail.
    public var order: MailOrder?

    public init(text: String = "", sender: String? = nil, subject: String? = nil, period: Period? = nil,
                accountId: Int? = nil, folder: String? = nil, direction: MailDirection? = nil, order: MailOrder? = nil) {
        self.text = text
        self.sender = sender
        self.subject = subject
        self.period = period
        self.accountId = accountId
        self.folder = folder
        self.direction = direction
        self.order = order
    }

    /// Whether the mails come in the order of their dates.
    public var isSortedByDate: Bool { order == nil || order == .oldest }

    /// False if the user typed something, but nothing the server could search for, like `???`.
    public var isSearchable: Bool {
        !serverQuery.isEmpty || (text.allSatisfy(\.isWhitespace) && sender == nil && subject == nil)
    }

    var serverQuery: String {
        [SearchText.serverQuery(for: text), SearchText.field("from", Self.asInAddresses(sender ?? "")),
         SearchText.field("subject", subject ?? "")]
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// "Müller" writes from an address with "mueller".
    private static func asInAddresses(_ name: String) -> String {
        [("ä", "ae"), ("ö", "oe"), ("ü", "ue"), ("ß", "ss")].reduce(name.lowercased()) { name, letter in
            name.replacingOccurrences(of: letter.0, with: letter.1)
        }
    }

    func queryItems(page: Int, pageSize: Int) -> [URLQueryItem] {
        // Careful: in this API `from` and `to` are dates, not addresses.
        let values: [(String, String?)] = [
            ("q", serverQuery.isEmpty ? nil : serverQuery),
            ("from", period?.start.map(Period.queryValue)),
            ("to", period?.end.map(Period.queryValue)),
            ("accountId", accountId.map(String.init)),
            ("folder", folder),
            ("direction", direction?.rawValue),
            ("sortBy", order?.field),
            ("sortOrder", order == nil ? nil : "asc"),
            ("page", String(page)),
            ("pageSize", String(pageSize))
        ]
        return values.compactMap { name, value in value.map { URLQueryItem(name: name, value: $0) } }
    }
}
