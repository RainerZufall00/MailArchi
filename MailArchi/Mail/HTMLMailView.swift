import SwiftUI
import WebKit

/// Shows an HTML mail at its full height, so it scrolls together with the native header above it.
///
/// Mails come from strangers: no JavaScript, no cookies, no navigation. Links open outside the app.
struct HTMLMailView: View {
    let document: String
    @State private var height: CGFloat = 1

    var body: some View {
        WebView(document: document, height: $height)
            .frame(height: height)
    }
}

private struct WebView: UIViewRepresentable {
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
        context.coordinator.parent = self
        guard context.coordinator.document != document else { return }
        context.coordinator.document = document
        view.loadHTMLString(document, baseURL: nil)
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var parent: WebView
        var document: String?
        private var observations: [NSKeyValueObservation] = []

        init(parent: WebView) {
            self.parent = parent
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
            let height = scrollView.contentSize.height
            guard !Self.isZoomed(scrollView), height > 0, abs(height - parent.height) > 0.5 else { return }
            // The size changes while SwiftUI is laying out, when state must not be changed.
            Task { parent.height = height }
        }

        private static func isZoomed(_ scrollView: UIScrollView) -> Bool {
            scrollView.zoomScale > scrollView.minimumZoomScale + 0.01
        }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard let url = action.request.url else { return .cancel }
            // Only the mail itself loads in here. Everything else would replace it, like a redirect in its HTML.
            if url.absoluteString == "about:blank" { return .allow }
            if action.navigationType == .linkActivated, ["http", "https", "mailto", "tel"].contains(url.scheme?.lowercased()) {
                parent.openURL(url)
            }
            return .cancel
        }
    }
}
