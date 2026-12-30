import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Talks to a real Mail-Archiver server.
public struct ArchiveClient: ArchiveAPI {
    let address: ServerAddress
    let key: String
    let headers: [ExtraHeader]
    let session: URLSession

    /// - Parameter headers: for a login in front of the server.
    public init(address: ServerAddress, key: String, headers: [ExtraHeader] = []) {
        self.init(address: address, key: key, headers: headers, configuration: .ephemeral)
    }

    /// Mails are cached by `OfflineStore` only, never in URLSession's own cache or cookies.
    init(address: ServerAddress, key: String, headers: [ExtraHeader] = [], configuration: URLSessionConfiguration) {
        self.address = address
        self.key = key
        self.headers = headers
        configuration.timeoutIntervalForRequest = 30
        session = URLSession(configuration: configuration, delegate: RedirectBlocker(), delegateQueue: nil)
    }

    public func accounts() async throws(ArchiveError) -> [MailAccount] {
        try await json("accounts")
    }

    public func folders(of accountId: Int) async throws(ArchiveError) -> [FolderNode] {
        try await json("accounts/\(accountId)/folders")
    }

    public func stats() async throws(ArchiveError) -> ArchiveStats {
        try await json("stats")
    }

    public func search(_ request: SearchRequest, page: Int, pageSize: Int) async throws(ArchiveError) -> MailPage {
        // The server would answer a query it can't read with every mail in the archive.
        guard request.isSearchable else { return MailPage(items: [], totalItems: 0) }
        return try await json("emails", query: request.queryItems(page: page, pageSize: pageSize))
    }

    public func mail(_ id: Int) async throws(ArchiveError) -> MailDetail {
        try await json("emails/\(id)")
    }

    public func attachment(_ attachmentId: Int, of mailId: Int) async throws(ArchiveError) -> Data {
        try await data("emails/\(mailId)/attachments/\(attachmentId)")
    }

    public func invoice(_ attachmentId: Int, of mailId: Int) async throws(ArchiveError) -> Data {
        try await data("emails/\(mailId)/attachments/\(attachmentId)/invoice-pdf")
    }

    public func message(_ id: Int, original: Bool) async throws(ArchiveError) -> Data {
        try await data("emails/\(id)/\(original ? "raw" : "eml")")
    }

    // MARK: Requests

    private func json<Value: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws(ArchiveError) -> Value {
        let data: Data
        do {
            data = try await self.data(path, query: query)
        } catch .downloadsDisabled {
            // Only downloads can be forbidden. A 403 here comes from something in front of the server.
            throw .notTheArchive
        }
        do {
            return try ArchiveJSON.decoder.decode(Value.self, from: data)
        } catch {
            throw .notTheArchive
        }
    }

    private func data(_ path: String, query: [URLQueryItem] = []) async throws(ArchiveError) -> Data {
        let (data, answer) = try await send(path, query: query)
        switch answer.statusCode {
        case 200..<300: return data
        // Redirects aren't followed: the API never sends any, a login page in front of it does.
        case 300..<400: throw .notTheArchive
        case 401: throw .keyRejected
        case 403: throw .downloadsDisabled
        case 404: throw await reasonForNotFound(path)
        case 429: throw .tooManyRequests(retryAfter: answer.value(forHTTPHeaderField: "Retry-After").flatMap(Int.init) ?? 60)
        default: throw .serverFailed(status: answer.statusCode)
        }
    }

    /// The server says 404 both for a missing mail and for a disabled API. `/accounts` tells them apart.
    private func reasonForNotFound(_ path: String) async -> ArchiveError {
        guard path != "accounts", let (_, answer) = try? await send("accounts") else { return .apiDisabled }
        return answer.statusCode == 200 ? .mailGone : .apiDisabled
    }

    private func send(_ path: String, query: [URLQueryItem] = []) async throws(ArchiveError) -> (Data, HTTPURLResponse) {
        var request = URLRequest(url: url(path, query: query))
        for header in headers { request.setValue(header.value, forHTTPHeaderField: header.name) }
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        do {
            let (data, response) = try await session.data(for: request)
            guard let answer = response as? HTTPURLResponse else { throw ArchiveError.unreachable }
            return (data, answer)
        } catch {
            throw Self.reason(for: error)
        }
    }

    func url(_ path: String, query: [URLQueryItem] = []) -> URL {
        let url = address.url.appending(path: "api/v1/\(path)")
        guard !query.isEmpty, var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        parts.queryItems = query
        // A plus sign stays as it is in URLComponents, but the server reads it as a space.
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return parts.url ?? url
    }

    static func reason(for error: any Error) -> ArchiveError {
        switch (error as? URLError)?.code {
        case .appTransportSecurityRequiresSecureConnection, .secureConnectionFailed, .serverCertificateUntrusted,
             .serverCertificateHasBadDate, .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid:
            .insecureConnection
        case .timedOut:
            .timedOut
        default:
            .unreachable
        }
    }
}

/// Keeps the API key and the other headers from following a redirect to another server.
private final class RedirectBlocker: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
