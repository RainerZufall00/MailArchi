import Foundation
import LocalAuthentication
import Observation

/// Keeps the archive locked until its owner has shown their face, their finger or the device's passcode.
@Observable
final class AppLock {
    var isEnabled: Bool {
        didSet { UserDefaults.standard.set(isEnabled, forKey: Self.key) }
    }
    private(set) var isLocked: Bool
    private var isAsking = false

    private static let key = "isLockEnabled"

    init() {
        let isEnabled = UserDefaults.standard.object(forKey: Self.key) as? Bool ?? true
        self.isEnabled = isEnabled
        isLocked = isEnabled
    }

    func lock() {
        isLocked = isEnabled
    }

    func unlock() async {
        guard isLocked, !isAsking else { return }
        isAsking = true
        defer { isAsking = false }
        let context = LAContext()
        // Without a passcode there is nothing to unlock with, and iOS doesn't protect the device either.
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else {
            isLocked = false
            return
        }
        let reason = String(localized: "Damit nur du dein Mail-Archiv öffnen kannst.")
        if (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) == true {
            isLocked = false
        }
    }

    /// The user has just entered the key and needs no second proof.
    func skip() {
        isLocked = false
    }
}
