import SwiftUI

struct SharedFile: Identifiable {
    let url: URL
    var id: URL { url }
}

/// The system's share sheet for a file that had to be loaded first. `ShareLink` wants its file at once and
/// couldn't tell the user why loading failed.
struct ShareSheet: UIViewControllerRepresentable {
    let file: SharedFile

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [file.url], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
