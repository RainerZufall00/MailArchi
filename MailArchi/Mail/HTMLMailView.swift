import MailArchiKit
import SwiftUI
import WebKit

/// Shows an HTML mail at its full height, so it scrolls together with the native header above it.
struct HTMLMailView: View {
    let document: String
    @State private var height: CGFloat = 1

    var body: some View {
        MailWebView(document: document, height: $height)
            .frame(height: height)
    }
}

private struct MailWebView: UIViewRepresentable {
    @Environment(\.openURL) private var openURL
    let document: String
    @Binding var height: CGFloat

    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView(frame: .zero, configuration: .forMails)
        view.navigationDelegate = context.coordinator
        view.allowsLinkPreview = false
        // Plain mails follow light and dark mode, so the app's background has to shine through.
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.scrollView.isScrollEnabled = false
        view.scrollView.contentInsetAdjustmentBehavior = .never
        context.coordinator.observe(view.scrollView)
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        context.coordinator.height = $height
        context.coordinator.openURL = openURL
        context.coordinator.show(document, in: view)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: MailNavigation {
        var height: Binding<CGFloat>?
        private var document: String?
        private var page = PageHeight()
        private var shrinking: Task<Void, Never>?
        /// A mail that crashes the web process would otherwise keep the device busy forever.
        private var remainingReloads = 0
        private var observations: [NSKeyValueObservation] = []

        func show(_ document: String, in view: WKWebView) {
            guard document != self.document else { return }
            self.document = document
            remainingReloads = 3
            page.startOver()
            view.loadHTMLString(document, baseURL: nil)
        }

        func observe(_ scrollView: UIScrollView) {
            observations = [
                scrollView.observe(\.contentSize) { [weak self] scrollView, _ in
                    MainActor.assumeIsolated { self?.fit(scrollView) }
                },
                // While zoomed in, the mail scrolls by itself. Otherwise only the screen around it does.
                scrollView.observe(\.zoomScale) { scrollView, _ in
                    MainActor.assumeIsolated { scrollView.isScrollEnabled = Self.isZoomed(scrollView) }
                }
            ]
        }

        private func fit(_ scrollView: UIScrollView) {
            guard !Self.isZoomed(scrollView) else { return }
            shrinking?.cancel()
            switch page.fit(scrollView.contentSize.height, width: scrollView.bounds.width) {
            case .none: break
            case .grown:
                // The size changes while SwiftUI is laying out, when state must not be changed.
                Task { showHeight() }
            case .mayShrink:
                shrinking = Task { [weak self, weak scrollView] in
                    try? await Task.sleep(for: .milliseconds(300))
                    guard !Task.isCancelled, let self, let scrollView, !Self.isZoomed(scrollView),
                          self.page.shrink(to: scrollView.contentSize.height) else { return }
                    showHeight()
                }
            }
        }

        private func showHeight() {
            height?.wrappedValue = page.value
        }

        private static func isZoomed(_ scrollView: UIScrollView) -> Bool {
            scrollView.zoomScale > scrollView.minimumZoomScale + 0.01
        }

        /// iOS may stop the web process while the app is in the background, which leaves an empty page.
        override func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            guard let document, remainingReloads > 0 else { return }
            remainingReloads -= 1
            webView.loadHTMLString(document, baseURL: nil)
        }
    }
}
