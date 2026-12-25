import Foundation

/// A mail as it is kept on the device.
public struct StoredMail: Codable, Hashable, Sendable {
    public var mail: MailDetail
    public var images: [InlineImage]

    public init(mail: MailDetail, images: [InlineImage] = []) {
        self.mail = mail
        self.images = images
    }
}

/// Keeps the mails opened last, so they can be read without a connection.
///
/// Plain files, encrypted by iOS as long as the device is locked and left out of backups.
public actor OfflineStore {
    /// Small things kept next to the mails.
    public enum Value: String, Sendable {
        case newestMails, recentSearches, pinnedSearches, accounts, foldedAccounts, overview
    }

    private let directory: URL
    private let maxMails: Int
    private let maxBytes: Int

    /// `directory` belongs to the store: `removeAll` deletes it.
    public init(directory: URL, maxMails: Int = 200, maxBytes: Int = 250_000_000) {
        self.directory = directory
        self.maxMails = maxMails
        self.maxBytes = maxBytes
    }

    // MARK: Mails

    /// The stored mail, if there is one. Counts as opening it.
    public func open(mail id: Int) -> StoredMail? {
        guard let stored: StoredMail = read(folder(of: id).appending(path: "mail.json")) else { return nil }
        touch(id)
        return stored
    }

    public func save(_ stored: StoredMail) {
        let folder = folder(of: stored.mail.id)
        write(stored.mail.summary, to: folder.appending(path: "summary.json"))
        write(stored, to: folder.appending(path: "mail.json"))
        touch(stored.mail.id)
        removeOldest()
    }

    public func remove(mail id: Int) {
        try? FileManager.default.removeItem(at: folder(of: id))
    }

    /// Stored mails, the one opened last first.
    public func recentMails() -> [MailSummary] {
        mailFolders().compactMap { read($0.url.appending(path: "summary.json")) }
    }

    // MARK: Attachments

    public func attachment(_ attachment: MailAttachment, of mailId: Int) -> URL? {
        let file = file(for: attachment, of: mailId)
        return FileManager.default.fileExists(atPath: file.path) ? file : nil
    }

    /// Stores an attachment under its own name, which previews and the share sheet show.
    public func save(_ data: Data, as attachment: MailAttachment, of mailId: Int) throws -> URL {
        let file = file(for: attachment, of: mailId)
        try write(data, to: file)
        removeOldest()
        return file
    }

    // MARK: Values

    public func value<Content: Decodable & Sendable>(_ value: Value) -> Content? {
        read(directory.appending(path: "\(value.rawValue).json"))
    }

    public func save(_ content: some Encodable & Sendable, as value: Value) {
        write(content, to: directory.appending(path: "\(value.rawValue).json"))
    }

    // MARK: Everything

    /// The bytes that `removeCopies` frees.
    public func size() -> Int {
        copies.reduce(0) { $0 + Self.size(of: $1) }
    }

    /// Removes what the server has as well, but nothing the user has set up in the app.
    public func removeCopies() {
        for file in copies { try? FileManager.default.removeItem(at: file) }
    }

    private var copies: [URL] {
        let settings = [Value.pinnedSearches, .foldedAccounts].map { "\($0.rawValue).json" }
        let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        return (files ?? []).filter { !settings.contains($0.lastPathComponent) }
    }

    public func removeAll() {
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: Files

    private var mailsFolder: URL { directory.appending(path: "mails") }

    private func folder(of mailId: Int) -> URL { mailsFolder.appending(path: String(mailId)) }

    private func file(for attachment: MailAttachment, of mailId: Int) -> URL {
        folder(of: mailId).appending(path: "attachments/\(attachment.id)/\(Self.safeName(attachment.fileName))")
    }

    /// Attachment names come from strangers. `../../x` must not leave the folder.
    static func safeName(_ name: String) -> String {
        let name = name.components(separatedBy: CharacterSet(charactersIn: "/\\:").union(.controlCharacters)).joined(separator: "_")
        let trimmed = name.trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        // File systems allow 255 bytes. Cutting at the front keeps the file type.
        return trimmed.isEmpty ? "attachment" : String(trimmed.suffix(100))
    }

    private func read<Content: Decodable>(_ file: URL) -> Content? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? ArchiveJSON.decoder.decode(Content.self, from: data)
    }

    /// The store is a copy of what the server has. If saving fails, the mail simply isn't there offline.
    private func write(_ content: some Encodable, to file: URL) {
        guard let data = try? ArchiveJSON.encoder.encode(content) else { return }
        try? write(data, to: file)
    }

    private func write(_ data: Data, to file: URL) throws {
        if !FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var directory = directory
            try? directory.setResourceValues(values)
        }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        #if canImport(Darwin)
        try data.write(to: file, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: file, options: .atomic)
        #endif
    }

    /// The folder's date says when the mail was opened last.
    private func touch(_ mailId: Int) {
        try? FileManager.default.setAttributes([.modificationDate: Date.now], ofItemAtPath: folder(of: mailId).path)
    }

    private func mailFolders() -> [(url: URL, opened: Date)] {
        let folders = try? FileManager.default.contentsOfDirectory(
            at: mailsFolder, includingPropertiesForKeys: [.contentModificationDateKey])
        return (folders ?? [])
            .map { ($0, (try? $0.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast) }
            .sorted { $0.1 > $1.1 }
    }

    /// Makes room. The mail opened last always stays, even if it is bigger than the limit.
    private func removeOldest() {
        var bytes = 0
        for (index, folder) in mailFolders().enumerated() {
            bytes += Self.size(of: folder.url)
            if index > 0, index >= maxMails || bytes > maxBytes {
                try? FileManager.default.removeItem(at: folder.url)
            }
        }
    }

    /// Of a file, or of everything in a folder.
    private static func size(of url: URL) -> Int {
        let files = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey])
        return ([url] + (files?.compactMap { $0 as? URL } ?? [])).reduce(0) { sum, file in
            sum + ((try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
        }
    }
}
