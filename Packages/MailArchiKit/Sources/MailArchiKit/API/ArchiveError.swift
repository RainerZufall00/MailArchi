import Foundation

/// Everything that can go wrong between the app and the server, in terms a user can act on.
public enum ArchiveError: Error, Hashable, Sendable {
    /// 401: the key is wrong, expired or was deleted.
    case keyRejected
    /// 404 for everything: the API is switched off on the server.
    case apiDisabled
    /// 404 for one mail while the API answers: deleted, or the key's user lost access.
    case mailGone
    /// 403: the server doesn't hand out attachments or whole messages.
    case downloadsDisabled
    /// 429: too many requests. The server says how many seconds to wait.
    case tooManyRequests(retryAfter: Int)
    /// Something other than Mail-Archiver answered, usually the login page of a reverse proxy.
    case notTheArchive
    /// The server reported an error of its own.
    case serverFailed(status: Int)
    /// No network, wrong address, or the server is off.
    case unreachable
    /// iOS refused the connection because it isn't encrypted or the certificate isn't trusted.
    case insecureConnection
    /// The device couldn't save a downloaded file.
    case storageFull
}
