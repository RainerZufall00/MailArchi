import Foundation
import MailArchiKit
import Observation

/// A server the user has connected to. Its secrets are in the keychain, under the server's ID.
struct Server: Codable, Hashable, Identifiable {
    var id = UUID()
    var address: ServerAddress
}

/// What the app needs to get past the server's door.
struct Login {
    var key: String
    /// For something that stands in front of the server and wants a login of its own.
    var headers: [ExtraHeader] = []

    init(key: String, headers: [ExtraHeader] = []) {
        self.key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        self.headers = headers
    }

    /// Nil if there is no key, or if the device is locked.
    init?(of server: UUID) {
        guard let key = Keychain.read(.key, of: server) else { return nil }
        self.key = String(decoding: key, as: UTF8.self)
        headers = Keychain.read(.headers, of: server).flatMap { try? JSONDecoder().decode([ExtraHeader].self, from: $0) } ?? []
    }

    func save(for server: UUID) -> Bool {
        guard Keychain.save(Data(key.utf8), as: .key, of: server) else { return false }
        guard !headers.isEmpty else { return true }
        guard let headers = try? JSONEncoder().encode(headers) else { return false }
        return Keychain.save(headers, as: .headers, of: server)
    }
}

/// Knows which archive is open, and opens and closes it.
@Observable
final class Session {
    enum ConnectionProblem: Error, Hashable {
        case address(ServerAddress.Problem)
        /// A header with this name or its value can't be sent.
        case header(String)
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
        guard archive == nil, let server = Self.loadServers().first, let login = Login(of: server.id) else { return }
        archive = Archive(server: server, login: login)
    }

    func connect(to address: String, login: Login) async throws(ConnectionProblem) {
        let server: Server
        do {
            server = Server(address: try ServerAddress(address))
        } catch {
            throw .address(error)
        }
        let accounts: [MailAccount]
        do {
            accounts = try await ArchiveClient(address: server.address, key: login.key, headers: login.headers).accounts()
        } catch {
            throw .archive(error)
        }
        guard !accounts.isEmpty else { throw .noAccounts }
        // Secrets of servers that no longer exist, for example after the app was deleted and installed again.
        Keychain.removeAll()
        guard login.save(for: server.id) else { throw .keychain }
        UserDefaults.standard.set(try? JSONEncoder().encode([server]), forKey: Self.serversKey)
        archive = Archive(server: server, login: login)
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
            WidgetUpdate.show(nil)
        }
        archive = nil
    }

    private static func loadServers() -> [Server] {
        UserDefaults.standard.data(forKey: serversKey)
            .flatMap { try? JSONDecoder().decode([Server].self, from: $0) } ?? []
    }
}
