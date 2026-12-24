import Foundation

/// A built-in archive with invented mails, for trying the app without a server.
///
/// Used by the demo mode, by Apple's reviewers and for the automatic screenshots. All dates are relative
/// to today, so the archive never looks abandoned.
public struct DemoArchive: ArchiveAPI {
    /// The language the mails are written in.
    public enum Language: CaseIterable, Sendable {
        case german, english

        func pick(_ german: String, _ english: String) -> String {
            self == .german ? german : english
        }
    }

    private let language: Language
    private let mails: [MailDetail]

    public init(language: Language, now: MailDate = .now()) {
        self.language = language
        mails = DemoMails.all(in: language, now: now).sorted { $0.sentDate > $1.sentDate }
    }

    public func accounts() -> [MailAccount] {
        let synced = Date.now.addingTimeInterval(-12 * 60)
        let late = Date.now.addingTimeInterval(-49 * 60 * 60)
        return [MailAccount(id: 1, name: language.pick("Privat", "Personal"), emailAddress: "jo@example.org", lastSync: synced),
                MailAccount(id: 2, name: language.pick("Verein", "Club"), emailAddress: "kasse@ruderclub.example", lastSync: late)]
    }

    public func folders(of accountId: Int) -> [FolderNode] {
        let paths = mails.filter { $0.accountId == accountId }.map(\.folderName)
        let counts = Dictionary(paths.map { ($0, 1) }, uniquingKeysWith: +)
        let roots = Set(counts.keys.map { String($0.prefix { $0 != "/" }) })
        // The inbox comes first, as in every mail app.
        return roots.sorted { $0 == "INBOX" || ($1 != "INBOX" && $0 < $1) }.map { root in
            let children = counts.keys.filter { $0.hasPrefix(root + "/") }.sorted().map { path in
                FolderNode(name: String(path.dropFirst(root.count + 1)), fullPath: path, totalCount: counts[path] ?? 0)
            }
            return FolderNode(name: root, fullPath: root, totalCount: counts[root] ?? 0, children: children)
        }
    }

    public func stats() -> ArchiveStats {
        ArchiveStats(emails: mails.count, attachments: mails.reduce(0) { $0 + $1.attachments.count })
    }

    public func search(_ request: SearchRequest, page: Int, pageSize: Int) -> MailPage {
        guard request.isSearchable else { return MailPage(items: [], totalItems: 0) }
        var found = mails.filter { matches($0, request) }
        switch request.order {
        case nil: break
        case .oldest: found.reverse()
        case .sender: found.sort { $0.from < $1.from }
        case .subject: found.sort { $0.subject < $1.subject }
        }
        return MailPage(items: found.dropFirst((page - 1) * pageSize).prefix(pageSize).map(\.summary), totalItems: found.count)
    }

    public func mail(_ id: Int) throws(ArchiveError) -> MailDetail {
        guard let mail = mails.first(where: { $0.id == id }) else { throw .mailGone }
        return mail
    }

    public func attachment(_ attachmentId: Int, of mailId: Int) throws(ArchiveError) -> Data {
        guard let attachment = try mail(mailId).attachments.first(where: { $0.id == attachmentId }) else { throw .mailGone }
        return switch attachment.contentType {
        case "image/png": DemoMails.logo
        case "text/xml": DemoMails.invoiceXML
        default: DemoMails.pdf(in: language)
        }
    }

    public func invoice(_ attachmentId: Int, of mailId: Int) throws(ArchiveError) -> Data {
        DemoMails.pdf(in: language)
    }

    public func message(_ id: Int, original: Bool) throws(ArchiveError) -> Data {
        DemoMails.message(for: try mail(id))
    }

    /// Follows the server's rules: every word must start some word in the mail, `from:` looks into the address.
    private func matches(_ mail: MailDetail, _ request: SearchRequest) -> Bool {
        if let accountId = request.accountId, mail.accountId != accountId { return false }
        if let period = request.period, !period.contains(mail.sentDate) { return false }
        if let direction = request.direction, mail.isOutgoing != (direction == .outgoing) { return false }
        if let folder = request.folder, mail.folderName != folder, !mail.folderName.hasPrefix(folder + "/") { return false }

        var query = Substring(request.serverQuery)
        while let match = query.firstMatch(of: #/(\w+):"([^"]*)"/#) {
            let field = switch match.1 {
            case "from": mail.from
            case "to": mail.to
            case "subject": mail.subject
            default: mail.text
            }
            guard field.localizedCaseInsensitiveContains(match.2) else { return false }
            query.removeSubrange(match.range)
        }
        let words = [mail.subject, mail.text, mail.from, mail.to].joined(separator: " ").lowercased()
            .split { !$0.isLetter && !$0.isNumber }
        return query.lowercased().split { !$0.isLetter && !$0.isNumber }
            .allSatisfy { term in words.contains { $0.hasPrefix(term) } }
    }
}
