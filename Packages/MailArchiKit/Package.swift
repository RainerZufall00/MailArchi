// swift-tools-version: 6.2
import PackageDescription

// Everything that doesn't need a screen: API client, search rules, mail parsing, storage.
// Only Foundation, so the tests also run on Linux (`swift test`).
let package = Package(
    name: "MailArchiKit",
    platforms: [.iOS("27.0"), .macOS(.v26)],
    products: [
        .library(name: "MailArchiKit", targets: ["MailArchiKit"])
    ],
    targets: [
        .target(name: "MailArchiKit"),
        .testTarget(name: "MailArchiKitTests", dependencies: ["MailArchiKit"], resources: [.copy("Fixtures")])
    ]
)
