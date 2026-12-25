import MailArchiKit
import Observation

/// Where the widget, Siri or a shortcut wants to go.
///
/// The screens pick it up as soon as they can: the app may still be starting, locked, or not be connected yet.
@Observable
final class Launch {
    enum Destination: Hashable {
        case overview
        /// The search field, with the keyboard open.
        case search
        case results(SearchRequest)
    }

    static let shared = Launch()

    var destination: Destination?
    /// What the user has said or written. The archive makes a destination of it.
    var sentence: String?

    private init() {}

    func open(_ link: AppLink) {
        destination = switch link {
        case .search: .search
        case .overview: .overview
        }
    }
}
