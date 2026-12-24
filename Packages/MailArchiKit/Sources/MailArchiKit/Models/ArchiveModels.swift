import Foundation

/// A mailbox the archive collects mails from.
public struct MailAccount: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var name: String
    public var emailAddress: String
    public var isEnabled: Bool
    /// "IMPORT" for mails from a file. Nothing is fetched for those.
    var provider: String?
    /// When the server last fetched mails. Use `lastSynced`, which knows about "never".
    var lastSync: Date

    public init(id: Int, name: String, emailAddress: String, isEnabled: Bool = true, lastSync: Date) {
        self.id = id
        self.name = name
        self.emailAddress = emailAddress
        self.isEnabled = isEnabled
        self.lastSync = lastSync
    }

    /// When the server last fetched mails, or nil if it never did. The server sends 1 January 1970 for that.
    public var lastSynced: Date? {
        lastSync.timeIntervalSince1970 > 0 ? lastSync : nil
    }

    /// Whether new mails should have arrived in the last 24 hours, but the server hasn't looked for any.
    public func isLate(now: Date = .now) -> Bool {
        guard isEnabled, provider != "IMPORT", let lastSynced else { return false }
        return now.timeIntervalSince(lastSynced) > 24 * 60 * 60
    }
}

public struct FolderNode: Codable, Identifiable, Hashable, Sendable {
    public var name: String
    public var fullPath: String
    /// Mails directly in this folder, without its subfolders.
    public var totalCount: Int
    public var children: [FolderNode]

    public init(name: String, fullPath: String, totalCount: Int, children: [FolderNode] = []) {
        self.name = name
        self.fullPath = fullPath
        self.totalCount = totalCount
        self.children = children
    }

    public var id: String { fullPath }

    /// What a search in this folder finds: the server always includes the subfolders.
    public var countIncludingChildren: Int {
        children.reduce(totalCount) { $0 + $1.countIncludingChildren }
    }
}

/// One line of a folder tree in a list.
public struct FolderRow: Identifiable, Hashable, Sendable {
    public let folder: FolderNode
    /// 0 for the folders at the top.
    public let depth: Int

    public var id: FolderNode.ID { folder.id }
}

extension [FolderNode] {
    /// The lines of this tree from top to bottom. Subfolders are only there if their parent is unfolded.
    public func rows(unfolded: Set<FolderNode.ID>) -> [FolderRow] {
        rows(unfolded: unfolded, depth: 0)
    }

    private func rows(unfolded: Set<FolderNode.ID>, depth: Int) -> [FolderRow] {
        flatMap { folder in
            let children = unfolded.contains(folder.id) ? folder.children.rows(unfolded: unfolded, depth: depth + 1) : []
            return [FolderRow(folder: folder, depth: depth)] + children
        }
    }
}

public struct ArchiveStats: Codable, Hashable, Sendable {
    public var emails: Int
    public var attachments: Int
    /// Empty unless the key belongs to an admin.
    var databaseSizeInMB: String?

    public var databaseBytes: Int? {
        databaseSizeInMB.flatMap(Double.init).map { Int($0 * 1_048_576) }
    }

    public init(emails: Int, attachments: Int) {
        self.emails = emails
        self.attachments = attachments
    }
}

/// A mail as it appears in a list. The API sends neither a preview text nor the sender's name.
public struct MailSummary: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var accountId: Int
    public var subject: String
    public var from: String
    public var to: String
    public var sentDate: MailDate
    public var isOutgoing: Bool
    public var hasAttachments: Bool
    public var folderName: String

    public init(id: Int, accountId: Int, subject: String, from: String, to: String, sentDate: MailDate,
                isOutgoing: Bool = false, hasAttachments: Bool = false, folderName: String) {
        self.id = id
        self.accountId = accountId
        self.subject = subject
        self.from = from
        self.to = to
        self.sentDate = sentDate
        self.isOutgoing = isOutgoing
        self.hasAttachments = hasAttachments
        self.folderName = folderName
    }

    /// The other side of the conversation: the sender, or the first recipient of a sent mail.
    public var correspondent: String {
        guard isOutgoing else { return from }
        return to.split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? to
    }
}

public struct MailPage: Codable, Hashable, Sendable {
    public var items: [MailSummary]
    public var totalItems: Int

    public init(items: [MailSummary], totalItems: Int) {
        self.items = items
        self.totalItems = totalItems
    }
}

public struct MailAttachment: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var fileName: String
    public var contentType: String
    public var size: Int

    public init(id: Int, fileName: String, contentType: String, size: Int) {
        self.id = id
        self.fileName = fileName
        self.contentType = contentType
        self.size = size
    }

    /// E-invoices are XML files, but not every XML file is one.
    public var isXML: Bool {
        fileName.lowercased().hasSuffix(".xml") || ["application/xml", "text/xml"].contains(contentType.lowercased())
    }
}

public struct MailDetail: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var accountId: Int
    public var subject: String
    public var from: String
    public var to: String
    public var cc: String
    /// Only known for mails sent from the archived account. Missing in mails stored by the first version.
    public var bcc: String?
    public var sentDate: MailDate
    public var isOutgoing: Bool
    public var hasAttachments: Bool
    public var folderName: String
    public var textBody: String?
    public var htmlBody: String?
    public var attachments: [MailAttachment]
    /// Whether the server kept the mail exactly as it was received.
    public var hasRawMessage: Bool

    public init(summary: MailSummary, cc: String = "", bcc: String? = nil, textBody: String? = nil, htmlBody: String? = nil,
                attachments: [MailAttachment] = [], hasRawMessage: Bool = false) {
        id = summary.id
        accountId = summary.accountId
        subject = summary.subject
        from = summary.from
        to = summary.to
        self.cc = cc
        self.bcc = bcc
        sentDate = summary.sentDate
        isOutgoing = summary.isOutgoing
        hasAttachments = summary.hasAttachments
        folderName = summary.folderName
        self.textBody = textBody
        self.htmlBody = htmlBody
        self.attachments = attachments
        self.hasRawMessage = hasRawMessage
    }

    public var summary: MailSummary {
        MailSummary(id: id, accountId: accountId, subject: subject, from: from, to: to, sentDate: sentDate,
                    isOutgoing: isOutgoing, hasAttachments: hasAttachments, folderName: folderName)
    }
}
