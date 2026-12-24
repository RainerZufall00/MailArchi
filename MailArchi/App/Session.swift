import Foundation
import MailArchiKit
import Observation

/// A server the user has connected to. The key itself is in the keychain, under the server's ID.
struct Server: Codable, Hashable, Identifiable {
    var id = UUID()
    var address: ServerAddress
}

/// Knows which archive is open, and opens and closes it.
@Observable
final class Session {
    enum ConnectionProblem: Error, Hashable {
        case address(ServerAddress.Problem)
        case archive(ArchiveError)
        /// The key works, but its user may not see any mailbox.
        case noAccounts
        case keychain
    }

    private(set) var archive: Archive?

    /// One server for now. The list is stored so that more can follow without a migration.
    private static let serversKey = "servers"

    init() {
        if ProcessInfo.processInfo.arguments.contains("-demo") {
            openDemo()
        } else {
            restore()
        }
    }

    /// Opens the archive of the last visit.
    ///
    /// iOS sometimes prepares apps while the device is locked, when the key can't be read. So this is called again
    /// as soon as the app is visible. Otherwise it would look as if the user had signed out.
    func restore() {
        guard archive == nil, let server = Self.loadServers().first, let key = Keychain.key(for: server.id) else { return }
        archive = Archive(server: server, key: key)
    }

    func connect(to address: String, key: String) async throws(ConnectionProblem) {
        let server: Server
        do {
            server = Server(address: try ServerAddress(address))
        } catch {
            throw .address(error)
        }
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let accounts: [MailAccount]
        do {
            accounts = try await ArchiveClient(address: server.address, key: key).accounts()
        } catch {
            throw .archive(error)
        }
        guard !accounts.isEmpty else { throw .noAccounts }
        // Keys of servers that no longer exist, for example after the app was deleted and installed again.
        Keychain.removeAll()
        guard Keychain.save(key, for: server.id) else { throw .keychain }
        UserDefaults.standard.set(try? JSONEncoder().encode([server]), forKey: Self.serversKey)
        archive = Archive(server: server, key: key)
    }

    func openDemo() {
        archive = Archive.demo()
    }

    /// Forgets the server and everything stored from it.
    func signOut() async {
        await archive?.store.removeAll()
        if archive?.isDemo == false {
            Keychain.removeAll()
            UserDefaults.standard.removeObject(forKey: Self.serversKey)
        }
        archive = nil
    }

    private static func loadServers() -> [Server] {
        UserDefaults.standard.data(forKey: serversKey)
            .flatMap { try? JSONDecoder().decode([Server].self, from: $0) } ?? []
    }
}
