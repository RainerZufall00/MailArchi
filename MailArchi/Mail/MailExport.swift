import MailArchiKit
import SwiftUI
import WebKit

/// The ways a whole mail can leave the app.
enum MailExport {
    case pdf
    case print
    /// The mail file, for other mail apps.
    case original

    /// Returns what the share sheet should offer. Nil if the system's print dialog is open instead.
    func start(with model: MailModel) async throws(ArchiveError) -> SharedFile? {
        if self == .original { return SharedFile(url: try await model.messageFile()) }
        guard let mail = model.mail else { throw model.error ?? .mailGone }
        let document = MailHTML.printout(of: mail, fields: Self.fields(of: mail, model.attachments), images: model.images)
        let file = try await model.save(pdf: await Paper.pdf(of: document))
        if self == .pdf { return SharedFile(url: file) }
        Probe.log("saved, presented: \(Self.presented)")
        // The share menu may still be closing. The dialog would silently stay away then.
        let limit = ContinuousClock.now + .seconds(3)
        while Self.presented != nil, ContinuousClock.now < limit { try? await Task.sleep(for: .milliseconds(50)) }
        Probe.log("free, presented: \(Self.presented)")
        UIPrintInteractionController.shared.printingItem = file
        let shown = UIPrintInteractionController.shared.present(animated: true) { _, done, error in
            Probe.log("closed \(done) \(String(describing: error))")
        }
        Probe.log("shown \(shown), presented: \(Self.presented)")
        return nil
    }

    private static var presented: String? {
        let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        return window?.rootViewController?.presentedViewController.map { "\(type(of: $0))" }
    }

    private static func fields(of mail: MailDetail, _ attachments: [MailAttachment]) -> [(name: String, value: String)] {
        [(String(localized: "Von"), mail.from), (String(localized: "An"), mail.to), (String(localized: "Kopie"), mail.cc),
         (String(localized: "Blindkopie"), mail.bcc ?? ""), (String(localized: "Datum"), mail.sentDate.full),
         (String(localized: "Anhänge"), attachments.map(\.fileName).joined(separator: ", "))]
    }
}

/// For the share menu of a mail.
struct ExportButtons: View {
    let start: (MailExport) -> Void

    var body: some View {
        Button("Als PDF teilen", systemImage: "text.document") { start(.pdf) }
        Button("Drucken", systemImage: "printer") { start(.print) }
        Button("Original teilen", systemImage: "envelope") { start(.original) }
    }
}

/// Lays a web page out on sheets of paper.
private enum Paper {
    /// In points. The formats of the world and of North America.
    private static var sheet: CGRect {
        Locale.current.measurementSystem == .us
            ? CGRect(x: 0, y: 0, width: 612, height: 792)
            : CGRect(x: 0, y: 0, width: 595, height: 842)
    }

    static func pdf(of document: String) async -> Data {
        Probe.log("start")
        let sheet = sheet
        let navigation = MailNavigation()
        let view = WKWebView(frame: sheet, configuration: .forMails)
        view.overrideUserInterfaceStyle = .light
        view.navigationDelegate = navigation
        view.loadHTMLString(document, baseURL: nil)
        // Pictures from a slow server must not hold up the rest.
        let limit = ContinuousClock.now + .seconds(15)
        while view.isLoading, ContinuousClock.now < limit { try? await Task.sleep(for: .milliseconds(100)) }
        // The web view doesn't keep it.
        withExtendedLifetime(navigation) {}
        Probe.log("loaded: \(!view.isLoading)")

        let renderer = SheetRenderer(sheet: sheet)
        renderer.addPrintFormatter(view.viewPrintFormatter(), startingAtPageAt: 0)
        renderer.prepare(forDrawingPages: NSRange(0..<renderer.numberOfPages))
        Probe.log("pages: \(renderer.numberOfPages)")
        return UIGraphicsPDFRenderer(bounds: sheet).pdfData { context in
            for page in 0..<renderer.numberOfPages {
                context.beginPage()
                renderer.drawPage(at: page, in: sheet)
            }
        }
    }
}

private nonisolated final class SheetRenderer: UIPrintPageRenderer {
    private let sheet: CGRect

    init(sheet: CGRect) {
        self.sheet = sheet
        super.init()
    }

    override var paperRect: CGRect { sheet }
    override var printableRect: CGRect { sheet.insetBy(dx: 42, dy: 48) }
}
