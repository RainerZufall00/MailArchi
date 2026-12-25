import MailArchiKit
import SwiftUI

@main
struct MailArchiApp: App {
    @State private var session = Session()
    @State private var lock = AppLock()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .environment(lock)
                #if DEBUG
                // For the UI tests: `XCUIDevice.appearance` changes nothing in the simulators of CI.
                .preferredColorScheme(ProcessInfo.processInfo.arguments.contains("-dark") ? .dark : nil)
                .overlay {
                    if let probe = UserDefaults.standard.string(forKey: "probe") { Probe(variant: probe).background(.white) }
                }
                #endif
        }
    }
}

struct RootView: View {
    @Environment(Session.self) private var session
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(TourView.seenKey) private var hasSeenTour = false

    var body: some View {
        Group {
            if !hasSeenTour {
                TourView { withAnimation { hasSeenTour = true } }
            } else if let archive = session.archive {
                ArchiveView()
                    .environment(archive)
                    .id(archive.id)
            } else {
                ConnectView()
            }
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active { session.restore() }
        }
        .onOpenURL { url in
            if let link = AppLink(url) { Launch.shared.open(link) }
        }
        // The demo contains nothing worth protecting.
        .modifier(LockCover(isActive: session.archive.map { !$0.isDemo } ?? false))
    }
}
