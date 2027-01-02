import Foundation
import Observation

/// One opened mail: shows the copy on the device at once and brings it up to date from the server.
@MainActor
@Observable
public final class MailModel {
    public enum ImageState: Hashable, Sendable {
        /// Nothing left to load.
        case complete
        case loading
        /// The images only come together with all attachments, and those are big. The user decides.
        case tooBig(bytes: Int)
        case failed(ArchiveError)
    }

    public let id: Int
    public private(set) var mail: MailDetail?
    public private(set) var images: [InlineImage] = []
    public private(set) var imageState = ImageState.complete
    /// Why there is no mail to show.
    public private(set) var error: ArchiveError?

    /// Nobody knows yet which images are attachments and which belong into the text.
    private var isSortingImages = false

    private let api: any ArchiveAPI
    private let store: OfflineStore

    /// Up to this size, the mail file is loaded without asking.
    private static let automaticLimit = 5_000_000

    public init(id: Int, api: any ArchiveAPI, store: OfflineStore) {
        self.id = id
        self.api = api
        self.store = store
    }

    /// The attachments worth listing: without the images already shown in the text. Until those are known, no image is
    /// listed, or the logos in a mail would be there for a moment and disappear again.
    public var attachments: [MailAttachment] {
        let attachments = mail?.attachments(notIn: images) ?? []
        return isSortingImages ? attachments.filter { !$0.contentType.hasPrefix("image/") } : attachments
    }

    public func load() async {
        error = nil
        if mail == nil, let stored = await store.open(mail: id) {
            images = stored.images
            show(stored.mail)
        }
        do {
            let loaded = try await api.mail(id)
            show(loaded)
            await store.save(StoredMail(mail: loaded, images: images))
        } catch .mailGone {
            await store.remove(mail: id)
            mail = nil
            imageState = .complete
            error = .mailGone
        } catch {
            // Without a connection, the copy on the device is good enough.
            if mail == nil, !Task.isCancelled { self.error = error }
        }
        if imageState == .loading { await loadImages() }
    }

    /// Says at once what happens to the images, so that nothing moves when they start to load.
    private func show(_ mail: MailDetail) {
        self.mail = mail
        let isMissingImages = mail.needsInlineImages && images.isEmpty
        let isTooBig = mail.estimatedMessageSize > Self.automaticLimit
        imageState = !isMissingImages ? .complete : isTooBig ? .tooBig(bytes: mail.estimatedMessageSize) : .loading
        isSortingImages = imageState == .loading
    }

    public func loadImages() async {
        guard let mail else { return }
        imageState = .loading
        defer { isSortingImages = false }
        do {
            // Always the rebuilt file: the server builds it the same way every time, an original can look like anything.
            images = mail.inlineImages(from: try await api.message(id, original: false))
            imageState = .complete
            await store.save(StoredMail(mail: mail, images: images))
        } catch {
            imageState = .failed(error)
        }
    }

    /// The attachment as a file people can read: an e-invoice becomes a PDF.
    public func readableFile(for attachment: MailAttachment) async throws(ArchiveError) -> URL {
        if attachment.isXML, let pdf = try await invoice(in: attachment) { return pdf }
        return try await file(for: attachment)
    }

    /// Nil if the attachment is no e-invoice, or if the server doesn't know how to read them.
    private func invoice(in attachment: MailAttachment) async throws(ArchiveError) -> URL? {
        let name = attachment.fileName.replacing(#/\.xml$/#.ignoresCase(), with: "") + ".pdf"
        let pdf = MailAttachment(id: attachment.id, fileName: name, contentType: "application/pdf", size: 0)
        if let file = await store.attachment(pdf, of: id) { return file }
        // An XML file that is already here was no invoice the last time.
        if await store.attachment(attachment, of: id) != nil { return nil }
        do {
            return try await save(try await api.invoice(attachment.id, of: id), as: pdf)
        } catch .mailGone, .serverFailed {
            return nil
        }
    }

    /// The attachment as it was sent.
    public func file(for attachment: MailAttachment) async throws(ArchiveError) -> URL {
        if let file = await store.attachment(attachment, of: id) { return file }
        return try await save(try await api.attachment(attachment.id, of: id), as: attachment)
    }

    /// The whole mail as a file other mail apps can open.
    public func messageFile() async throws(ArchiveError) -> URL {
        try await save(try await api.message(id, original: mail?.hasRawMessage ?? false), type: "eml")
    }

    /// Keeps a printout of the mail as a file.
    public func save(pdf: Data) async throws(ArchiveError) -> URL {
        try await save(pdf, type: "pdf")
    }

    /// Something made from the whole mail, named after its subject.
    private func save(_ data: Data, type: String) async throws(ArchiveError) -> URL {
        let subject = mail.flatMap { $0.subject.isEmpty ? nil : $0.subject } ?? "Mail"
        // No attachment has the number 0.
        return try await save(data, as: MailAttachment(id: 0, fileName: "\(subject).\(type)", contentType: "", size: data.count))
    }

    private func save(_ data: Data, as attachment: MailAttachment) async throws(ArchiveError) -> URL {
        do {
            return try await store.save(data, as: attachment, of: id)
        } catch {
            throw .storageFull
        }
    }
}
