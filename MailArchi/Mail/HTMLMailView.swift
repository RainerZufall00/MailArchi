import SwiftUI
import WebKit

/// Shows an HTML mail at its full height, so it scrolls together with the native header above it.
///
/// Mails come from strangers: no JavaScript, no cookies, no navigation. Links open outside the app.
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
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame: .zero, configuration: configuration)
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

    final class Coordinator: NSObject, WKNavigationDelegate {
        var height: Binding<CGFloat>?
        var openURL: OpenURLAction?
        private var document: String?
        // Limits for mails that would otherwise keep the device busy forever: by crashing the web process, or by
        // always being a little higher than the space they get.
        private var remainingReloads = 0
        private var remainingFits = 0
        private var observations: [NSKeyValueObservation] = []

        func show(_ document: String, in view: WKWebView) {
            guard document != self.document else { return }
            self.document = document
            remainingReloads = 3
            remainingFits = 200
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
            let newHeight = scrollView.contentSize.height
            guard let height, remainingFits > 0, !Self.isZoomed(scrollView), newHeight > 0,
                  abs(newHeight - height.wrappedValue) > 0.5 else { return }
            remainingFits -= 1
            // The size changes while SwiftUI is laying out, when state must not be changed.
            Task { height.wrappedValue = newHeight }
        }

        private static func isZoomed(_ scrollView: UIScrollView) -> Bool {
            scrollView.zoomScale > scrollView.minimumZoomScale + 0.01
        }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard let url = action.request.url else { return .cancel }
            // Only the mail itself loads in here. Everything else would replace it, like a redirect in its HTML.
            if url.absoluteString == "about:blank" { return .allow }
            if action.navigationType == .linkActivated, ["http", "https", "mailto", "tel"].contains(url.scheme?.lowercased()) {
                openURL?(url)
            }
            return .cancel
        }

        /// iOS may stop the web process while the app is in the background, which leaves an empty page.
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            guard let document, remainingReloads > 0 else { return }
            remainingReloads -= 1
            webView.loadHTMLString(document, baseURL: nil)
        }
    }
}
