#if DEBUG
import MailArchiKit
import SwiftUI
import WebKit

/// Measures ways to print a mail. Only for one look, comes out again.
struct Probe: View {
    let variant: String
    @State private var lines: [String] = []
    @State private var start = ContinuousClock.now

    var body: some View {
        VStack(alignment: .leading) {
            ForEach(lines, id: \.self) { Text(verbatim: $0).font(.caption.monospaced()) }
            if let picture { Image(uiImage: picture).border(.red) }
            Spacer()
        }
        .padding()
        .task { await run() }
    }

    private func log(_ text: String) async {
        lines.append("\(start.duration(to: .now).formatted(.units(allowed: [.milliseconds]))) \(text)")
        try? await Task.sleep(for: .milliseconds(150))
    }

    private let document = MailHTML.document(for: "<h1>Rechnung</h1>" + String(repeating: "<p>Guten Tag, wir buchen den Betrag in zwei Wochen ab.</p>", count: 80))
    private let sheet = CGRect(x: 0, y: 0, width: 595, height: 842)

    private func run() async {
        await log("start \(variant)")
        let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        await log("window \(window != nil)")
        switch variant {
        case "A", "B", "C", "D", "H":
            let view = WKWebView(frame: sheet, configuration: .forMails)
            if variant == "B" || variant == "D" { window?.insertSubview(view, at: 0) }
            view.loadHTMLString(document, baseURL: nil)
            await log("loading")
            for _ in 0..<100 where view.isLoading { try? await Task.sleep(for: .milliseconds(100)) }
            await log("loaded: \(!view.isLoading)")
            if variant == "C" || variant == "D" {
                do { await describe(try await view.pdf()) } catch { await log("\(error)") }
            } else if variant == "H" {
                UIPrintInteractionController.shared.printFormatter = view.viewPrintFormatter()
                let shown = UIPrintInteractionController.shared.present(animated: true) { _, done, error in
                    lines.append("closed \(done) \(String(describing: error))")
                }
                await log("shown \(shown)")
            } else {
                let renderer = UIPrintPageRenderer()
                renderer.addPrintFormatter(view.viewPrintFormatter(), startingAtPageAt: 0)
                renderer.setValue(NSValue(cgRect: sheet), forKey: "paperRect")
                renderer.setValue(NSValue(cgRect: sheet.insetBy(dx: 42, dy: 48)), forKey: "printableRect")
                await log("renderer")
                let count = renderer.numberOfPages
                await log("pages \(count)")
                renderer.prepare(forDrawingPages: NSRange(0..<count))
                await log("prepared")
                let data = UIGraphicsPDFRenderer(bounds: sheet).pdfData { context in
                    for page in 0..<count { context.beginPage(); renderer.drawPage(at: page, in: sheet) }
                }
                await describe(data)
            }
            view.removeFromSuperview()
        case "E":
            let page = WebPage(configuration: .forMails)
            do {
                for try await event in page.load(html: document) where event == .finished { break }
                await log("loaded")
                await describe(try await page.exported(as: .pdf(region: .contents, allowTransparentBackground: false)))
            } catch { await log("\(error)") }
        default:
            let data = UIGraphicsPDFRenderer(bounds: sheet).pdfData { $0.beginPage(); ("Hallo" as NSString).draw(at: .zero, withAttributes: nil) }
            let file = URL.temporaryDirectory.appending(path: "probe.pdf")
            try? data.write(to: file)
            await log("can print \(UIPrintInteractionController.canPrint(file)) \(UIPrintInteractionController.isPrintingAvailable)")
            UIPrintInteractionController.shared.printingItem = file
            let closed: UIPrintInteractionController.CompletionHandler = { _, done, error in
                lines.append("closed \(done) \(String(describing: error))")
            }
            let shown = if variant == "G", let window {
                UIPrintInteractionController.shared.present(from: CGRect(x: 200, y: 200, width: 1, height: 1), in: window, animated: true, completionHandler: closed)
            } else {
                UIPrintInteractionController.shared.present(animated: true, completionHandler: closed)
            }
            await log("shown \(shown)")
        }
        try? await Task.sleep(for: .seconds(5))
        await log("fertig")
    }

    private func describe(_ data: Data) async {
        let pdf = CGDataProvider(data: data as CFData).flatMap(CGPDFDocument.init)
        await log("pdf \(data.count) bytes, \(pdf?.numberOfPages ?? -1) pages, \(String(describing: pdf?.page(at: 1)?.getBoxRect(.mediaBox)))")
        if let page = pdf?.page(at: 1) {
            // Whether there is anything on it.
            let image = UIGraphicsImageRenderer(size: CGSize(width: 200, height: 283)).image { context in
                context.cgContext.translateBy(x: 0, y: 283)
                context.cgContext.scaleBy(x: 200 / 595, y: -200 / 595)
                context.cgContext.drawPDFPage(page)
            }
            picture = image
        }
    }

    @State private var picture: UIImage?
}
#endif
