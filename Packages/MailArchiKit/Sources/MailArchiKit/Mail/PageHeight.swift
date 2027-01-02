import Foundation

/// The height of the space a mail gets on the screen.
///
/// The mail reports how high it is, but that depends on the space it has. Followed blindly, some mails would tremble:
/// they are a little higher than any space they get, or change between two heights.
public struct PageHeight: Sendable {
    public enum Change: Sendable {
        case none
        /// `value` has changed.
        case grown
        /// The mail seems to be lower than its space. Ask `shrink` once it has come to rest: a page that loads again is
        /// empty for a moment.
        case mayShrink
    }

    public private(set) var value = 1.0
    private var width = 0.0
    private var remainingGrowths = growths
    private var remainingShrinks = shrinks

    /// Images arrive one by one, and each one can make the mail higher.
    private static let growths = 200
    /// A mail that wants to shrink more often goes back and forth. The bigger height shows all of it.
    private static let shrinks = 3
    /// What is left after rounding.
    private static let tolerance = 1.0

    public init() {}

    /// Another page is going to load. It gets the same space until it says otherwise.
    public mutating func startOver() {
        remainingGrowths = Self.growths
        remainingShrinks = Self.shrinks
    }

    public mutating func fit(_ height: Double, width: Double) -> Change {
        // Before it has a place on the screen, a mail has no width, and every letter a line of its own.
        guard height > 0, width > 0 else { return .none }
        if width != self.width {
            self.width = width
            startOver()
        }
        if height > value + Self.tolerance, remainingGrowths > 0 {
            remainingGrowths -= 1
            value = height.rounded(.up)
            return .grown
        }
        return height < value - Self.tolerance && remainingShrinks > 0 ? .mayShrink : .none
    }

    /// Whether `value` has changed.
    public mutating func shrink(to height: Double) -> Bool {
        guard height > 0, height < value - Self.tolerance, remainingShrinks > 0 else { return false }
        remainingShrinks -= 1
        value = height.rounded(.up)
        return true
    }
}
