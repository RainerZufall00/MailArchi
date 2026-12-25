import SwiftUI
import WebKit

/// Looks for words in a mail, with the find bar of the system.
///
/// `HTMLMailView` is as high as its mail and can't scroll to what was found. So meanwhile, the mail fills the screen in
/// a web view that scrolls by itself. That works for plain text as well.
struct MailFinder: View {
    @Environment(\.openURL) private var openURL
    /// Made for the whole screen, because the find bar darkens everything around what it found.
    let document: String
    /// The user has closed the find bar.
    let onEnd: () -> Void

    @State private var page: WebPage?
    @State private var isFinding = false

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            if let page {
                WebView(page)
                    .webViewContentBackground(.hidden)
                    .findNavigator(isPresented: $isFinding)
            }
        }
        .task {
            let page = WebPage(configuration: .forMails, navigationDecider: MailNavigation(openURL: openURL))
            self.page = page
            do {
                // The rest is pictures, and nobody searches those.
                for try await event in page.load(html: document) where event == .committed { break }
            } catch {}
            isFinding = true
        }
        .onChange(of: isFinding) { if !isFinding { onEnd() } }
    }
}
