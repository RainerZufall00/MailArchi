import MailArchiKit
import QuickLook
import SwiftUI

/// One mail: header, attachments and text are native, only an HTML body is shown by WebKit.
struct MailView: View {
    @Environment(Archive.self) private var archive
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let open: OpenMail
    let show: (OpenMail) -> Void
    /// Opens the results for something in this mail.
    let search: (SearchRequest) -> Void

    static let width: CGFloat = 820

    @State private var loaded: MailModel?
    @State private var isFinding = false
    @State private var previewedFile: URL?
    @State private var sharedFile: SharedFile?
    @State private var isExporting = false
    @State private var problem: Explanation?

    /// Nil for a moment after a step to the next mail, so its header never stands above the text of the last one.
    private var model: MailModel? { loaded?.id == open.mail.id ? loaded : nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                MailHeader(mail: open.mail, cc: model?.mail?.cc ?? "", bcc: model?.mail?.bcc ?? "", search: search)
                if let model {
                    AttachmentList(model: model, previewedFile: $previewedFile, sharedFile: $sharedFile, problem: $problem)
                    MissingImages(model: model)
                    MailBody(model: model)
                }
            }
            .padding(.horizontal)
            .padding(.bottom)
            .frame(maxWidth: Self.width)
            .frame(maxWidth: .infinity)
        }
        // A new mail starts at the top.
        .id(open.mail.id)
        .overlay {
            if isFinding, let model, let mail = model.mail {
                MailFinder(document: MailHTML.document(for: MailHTML.body(of: mail), images: model.images,
                                                       width: Int(Self.width))) { isFinding = false }
            }
        }
        // On top of the mail. Above its text, it would push the text down and let it jump back.
        .overlay(alignment: .bottom) {
            if model?.imageState == .loading {
                Label { Text("Bilder werden geladen …") } icon: { ProgressView() }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: .capsule)
                    .padding(.bottom, 12)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        // The find bar is there.
        .toolbarVisibility(isFinding ? .hidden : .automatic, for: .bottomBar)
        .onChange(of: open.mail.id) { isFinding = false }
        .task(id: open.mail.id) {
            let model = MailModel(id: open.mail.id, api: archive.api, store: archive.store)
            loaded = model
            await model.load()
        }
        .quickLookPreview($previewedFile)
        .sheet(item: $sharedFile) { ShareSheet(file: $0) }
        .problemAlert($problem)
    }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        let neighbors = open.list.neighbors(of: open.mail)
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button("Vorherige Mail", systemImage: "chevron.up") { step(to: neighbors.previous) }
                .disabled(neighbors.previous == nil)
                .keyboardShortcut(.upArrow, modifiers: .command)
            Button("Nächste Mail", systemImage: "chevron.down") { step(to: neighbors.next) }
                .disabled(neighbors.next == nil)
                .keyboardShortcut(.downArrow, modifiers: .command)
        }
        if horizontalSizeClass == .regular {
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItemGroup(placement: .topBarTrailing) {
                shareMenu
                findButton
                webLink
            }
        } else {
            ToolbarItemGroup(placement: .bottomBar) {
                shareMenu
                findButton
            }
            ToolbarSpacer(.flexible, placement: .bottomBar)
            ToolbarItem(placement: .bottomBar) { webLink }
        }
    }

    private var shareMenu: some View {
        Menu {
            ExportButtons(start: export)
        } label: {
            if isExporting {
                ProgressView()
            } else {
                Label("Teilen", systemImage: "square.and.arrow.up")
            }
        }
        .disabled(model?.mail == nil || isExporting)
    }

    private var findButton: some View {
        Button("In der Mail suchen", systemImage: "text.magnifyingglass") { isFinding = true }
            .keyboardShortcut("f")
            .disabled(model?.mail == nil)
    }

    @ViewBuilder
    private var webLink: some View {
        if let address = archive.address {
            Link(destination: address.webPage(ofMail: open.mail.id)) {
                Label("Im Web öffnen", systemImage: "safari")
                    .labelStyle(.titleAndIcon)
            }
        }
    }

    // MARK: Actions

    private func step(to mail: MailSummary?) {
        guard let mail else { return }
        show(OpenMail(mail: mail, list: open.list))
        Task { await open.list.loadMore(after: mail) }
    }

    private func export(_ export: MailExport) {
        guard let model else { return }
        isExporting = true
        Task {
            defer { isExporting = false }
            do throws(ArchiveError) {
                sharedFile = try await export.start(with: model)
            } catch {
                problem = error.explanation
            }
        }
    }
}

// MARK: - Header

private struct MailHeader: View {
    let mail: MailSummary
    let cc: String
    let bcc: String
    let search: (SearchRequest) -> Void
    @State private var showsAllRecipients = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(mail.displaySubject)
                .font(.title2.bold())
                .textSelection(.enabled)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .top, spacing: 12) {
                Button(action: searchCorrespondent) { StampView(address: mail.correspondent, size: 48) }
                    .buttonStyle(.plain)
                    // The button below does the same and says what it is.
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    // On one line if possible: a hyphen at the end of a line looks like a part of the address.
                    sender
                        .font(.callout.weight(.semibold))
                        .lineLimit(showsAllRecipients ? nil : 1)
                        .minimumScaleFactor(0.7)
                    Group {
                        Text("An \(mail.to)")
                            .lineLimit(showsAllRecipients ? nil : 1)
                        if !cc.isEmpty {
                            Text("Kopie an \(cc)")
                                .lineLimit(showsAllRecipients ? nil : 1)
                        }
                        if !bcc.isEmpty {
                            Text("Blindkopie an \(bcc)")
                                .lineLimit(showsAllRecipients ? nil : 1)
                        }
                        Text(mail.sentDate.full)
                        Text(FolderName.display(mail.folderName))
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(.rect)
            .onTapGesture { withAnimation { showsAllRecipients.toggle() } }
            related
        }
        .padding(.top, 8)
    }

    /// In a sent mail, the other side is the recipient, and more mails of the user are of no use.
    @ViewBuilder
    private var sender: some View {
        if mail.isOutgoing {
            Text(mail.from).textSelection(.enabled)
        } else {
            Button(mail.from, action: searchCorrespondent)
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Adresse kopieren", systemImage: "document.on.document") { UIPasteboard.general.string = mail.from }
                }
        }
    }

    private var related: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { relatedButtons }
            VStack(alignment: .leading, spacing: 8) { relatedButtons }
        }
        .font(.subheadline)
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
    }

    @ViewBuilder
    private var relatedButtons: some View {
        if mail.fromCorrespondent != nil {
            Button(mail.isOutgoing ? "Mails vom Empfänger" : "Mails vom Absender", systemImage: "person.crop.circle",
                   action: searchCorrespondent)
        }
        if let request = mail.withSameSubject {
            Button("Gleicher Betreff", systemImage: "text.bubble") { search(request) }
        }
    }

    private func searchCorrespondent() {
        if let request = mail.fromCorrespondent { search(request) }
    }
}

// MARK: - Attachments

private struct AttachmentList: View {
    let model: MailModel
    @Binding var previewedFile: URL?
    @Binding var sharedFile: SharedFile?
    @Binding var problem: Explanation?
    @State private var loading: MailAttachment.ID?

    var body: some View {
        ForEach(model.attachments) { attachment in
            Button { load(attachment) { previewedFile = $0 } } label: {
                HStack(spacing: 13) {
                    FileIcon(name: attachment.fileName)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(attachment.fileName)
                            .font(.callout.weight(.semibold))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Text(verbatim: attachment.size.formatted(.byteCount(style: .file)))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if loading == attachment.id {
                        ProgressView()
                    } else {
                        Image(systemName: "chevron.right").foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(.fill.tertiary, in: .rect(cornerRadius: 20))
                .contentShape(.rect(cornerRadius: 20))
            }
            .buttonStyle(.plain)
            .disabled(loading != nil)
            .contextMenu {
                // The preview may have been a PDF made from it.
                Button("Original teilen", systemImage: "square.and.arrow.up") {
                    load(attachment, asSent: true) { sharedFile = SharedFile(url: $0) }
                }
            }
        }
    }

    private func load(_ attachment: MailAttachment, asSent: Bool = false, then use: @escaping (URL) -> Void) {
        loading = attachment.id
        Task {
            defer { loading = nil }
            do throws(ArchiveError) {
                use(try await asSent ? model.file(for: attachment) : model.readableFile(for: attachment))
            } catch {
                problem = error.explanation
            }
        }
    }
}

/// Explains why images inside the text are missing, if they are.
private struct MissingImages: View {
    let model: MailModel

    var body: some View {
        switch model.imageState {
        case .complete, .loading:
            EmptyView()
        case .tooBig(let bytes):
            Button { Task { await model.loadImages() } } label: {
                Label("Bilder im Text laden (\(bytes.formatted(.byteCount(style: .file))))", systemImage: "photo")
            }
            .buttonStyle(.bordered)
        case .failed(let error):
            Label("Die Bilder im Text fehlen. \(String(localized: error.explanation.title)).", systemImage: "photo.badge.exclamationmark")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Body

private struct MailBody: View {
    let model: MailModel

    var body: some View {
        if let error = model.error {
            ProblemView(explanation: error.explanation, retry: error == .mailGone ? nil : { await model.load() })
        } else if let mail = model.mail {
            if let html = mail.htmlBody, !html.isEmpty {
                HTMLMailView(document: MailHTML.document(for: html, images: model.images))
                    .clipShape(.rect(cornerRadius: MailHTML.isDesigned(html) ? 18 : 0))
            } else if let text = mail.textBody, !text.isEmpty {
                PlainMailText(text: text)
            } else {
                Text("Diese Mail hat keinen Text.")
                    .foregroundStyle(.secondary)
            }
        } else {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.top, 40)
        }
    }
}

private struct PlainMailText: View {
    let text: String
    @State private var linked: AttributedString?

    var body: some View {
        Text(linked ?? AttributedString(text))
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .task(id: text) { linked = Self.link(text) }
    }

    /// Makes web and mail addresses tappable.
    private static func link(_ text: String) -> AttributedString {
        var result = AttributedString(text)
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        for match in detector?.matches(in: text, range: NSRange(text.startIndex..., in: text)) ?? [] {
            guard let url = match.url, let range = Range(match.range, in: text),
                  let lower = AttributedString.Index(range.lowerBound, within: result),
                  let upper = AttributedString.Index(range.upperBound, within: result) else { continue }
            result[lower..<upper].link = url
        }
        return result
    }
}
