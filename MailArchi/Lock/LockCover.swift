import SwiftUI

/// Covers the app while it is locked or in the app switcher.
///
/// The cover is a window of its own, because sheets and file previews would lie above anything in the
/// app's window.
struct LockCover: ViewModifier {
    @Environment(AppLock.self) private var lock
    @Environment(\.scenePhase) private var scenePhase
    /// False if there is nothing to protect.
    let isActive: Bool
    @State private var cover = CoverWindow()

    func body(content: Content) -> some View {
        content
            .background(SceneReader { cover.scene = $0 })
            .onChange(of: isCovered, initial: true) { cover.show(isCovered, lock: lock) }
            .onChange(of: isActive) {
                if isActive, scenePhase == .active { Task { await lock.activate() } }
            }
            .onChange(of: scenePhase, initial: true) {
                switch scenePhase {
                case .background: lock.lock()
                case .active where isActive: Task { await lock.activate() }
                default: break
                }
            }
    }

    private var isCovered: Bool {
        isActive && lock.isEnabled && (lock.isLocked || scenePhase != .active)
    }
}

private struct LockView: View {
    let lock: AppLock

    var body: some View {
        VStack(spacing: 28) {
            Image(.logo)
                .resizable()
                .frame(width: 112, height: 112)
                .clipShape(.rect(cornerRadius: 26, style: .continuous))
                .accessibilityHidden(true)
            // Appears when Face ID was cancelled or failed.
            Button("Entsperren", systemImage: "lock.open") { Task { await lock.unlock() } }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .opacity(lock.isLocked ? 1 : 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}

private final class CoverWindow {
    weak var scene: UIWindowScene? {
        didSet { if scene !== oldValue { window = nil; update() } }
    }
    private var window: UIWindow?
    private var isShown = false
    private var lock: AppLock?

    func show(_ isShown: Bool, lock: AppLock) {
        self.isShown = isShown
        self.lock = lock
        update()
    }

    private func update() {
        guard isShown, let scene, let lock else {
            window?.isHidden = true
            return
        }
        if window == nil {
            let window = UIWindow(windowScene: scene)
            window.windowLevel = .alert + 1
            window.rootViewController = UIHostingController(rootView: LockView(lock: lock))
            self.window = window
        }
        window?.isHidden = false
    }
}

/// Tells which scene a view is in.
private struct SceneReader: UIViewRepresentable {
    let onChange: (UIWindowScene?) -> Void

    func makeUIView(context: Context) -> ReaderView { ReaderView() }
    func updateUIView(_ view: ReaderView, context: Context) { view.onChange = onChange }

    final class ReaderView: UIView {
        var onChange: ((UIWindowScene?) -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if let scene = window?.windowScene { onChange?(scene) }
        }
    }
}
