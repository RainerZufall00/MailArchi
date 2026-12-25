import SwiftUI
import WebKit

// Mails come from strangers: no JavaScript, no cookies, no navigation. Links open outside the app.

extension WKWebViewConfiguration {
    static var forMails: WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.websiteDataStore = .nonPersistent()
        return configuration
    }
}

extension WebPage.Configuration {
    static var forMails: WebPage.Configuration {
        var configuration = WebPage.Configuration()
        configuration.defaultNavigationPreferences.allowsContentJavaScript = false
        configuration.websiteDataStore = .nonPersistent()
        return configuration
    }
}

/// Keeps the mail in its web view.
class MailNavigation: NSObject, WKNavigationDelegate, WebPage.NavigationDeciding {
    /// Without it, links do nothing.
    var openURL: OpenURLAction?

    init(openURL: OpenURLAction? = nil) {
        self.openURL = openURL
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        policy(for: action.request, action.navigationType)
    }

    func decidePolicy(for action: WebPage.NavigationAction,
                      preferences: inout WebPage.NavigationPreferences) async -> WKNavigationActionPolicy {
        policy(for: action.request, action.navigationType)
    }

    /// Only here so that a subclass can override it. WebKit would never call it there otherwise.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {}

    private func policy(for request: URLRequest, _ type: WKNavigationType) -> WKNavigationActionPolicy {
        guard let url = request.url else { return .cancel }
        // Only the mail itself loads in here. Everything else would replace it, like a redirect in its HTML.
        if url.absoluteString == "about:blank" { return .allow }
        if type == .linkActivated, ["http", "https", "mailto", "tel"].contains(url.scheme?.lowercased()) {
            openURL?(url)
        }
        return .cancel
    }
}
