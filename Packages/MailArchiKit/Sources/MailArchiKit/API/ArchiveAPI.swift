import Foundation

/// The parts of Mail-Archiver's API the app uses. Reading only, by design.
public protocol ArchiveAPI: Sendable {
    func accounts() async throws(ArchiveError) -> [MailAccount]
    func folders(of accountId: Int) async throws(ArchiveError) -> [FolderNode]
    func stats() async throws(ArchiveError) -> ArchiveStats
    /// `page` starts at 1. The server returns 100 mails per page at most.
    func search(_ request: SearchRequest, page: Int, pageSize: Int) async throws(ArchiveError) -> MailPage
    func mail(_ id: Int) async throws(ArchiveError) -> MailDetail
    func attachment(_ attachmentId: Int, of mailId: Int) async throws(ArchiveError) -> Data
    /// The e-invoice in an XML attachment as a PDF. Fails with `mailGone` if the attachment is no invoice.
    func invoice(_ attachmentId: Int, of mailId: Int) async throws(ArchiveError) -> Data
    /// The mail as a file: the original if the server kept it, otherwise rebuilt from the archive.
    func message(_ id: Int, original: Bool) async throws(ArchiveError) -> Data
}

extension ArchiveAPI {
    /// How many mails a search finds, without loading them.
    func count(_ request: SearchRequest) async throws(ArchiveError) -> Int {
        try await search(request, page: 1, pageSize: 1).totalItems
    }
}
