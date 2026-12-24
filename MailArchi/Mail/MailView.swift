import MailArchiKit
import QuickLook
import SwiftUI

/// One mail: header, attachments and text are native, only an HTML body is shown by WebKit.
struct MailView: View {
    @Environment(Archive.self) private var archive
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let open: OpenMail
    let show: (OpenMail) -> Void

    @State private var loaded: MailModel?
    @State private var previewedFile: URL?
    @State private var sharedFile: SharedFile?
    @State private var isPreparingShare = false
    @State private var problem: Explanation?

    /// Nil for a moment after a step to the next mail, so its header never stands above the text of the last one.
    private var model: MailModel? { loaded?.id == open.mail.id ? loaded : nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                MailHeader(mail: open.mail, cc: model?.mail?.cc ?? "", bcc: model?.mail?.bcc ?? "")
                if let model {
                    AttachmentList(model: model, previewedFile: $previewedFile, sharedFile: $sharedFile, problem: $problem)
                    MissingImages(model: model)
                    MailBody(model: model)
                }
            }
            .padding(.horizontal)
            .padding(.bottom)
            .frame(maxWidth: 820)
            .frame(maxWidth: .infinity)
        }
        // A new mail starts at the top.
        .id(open.mail.id)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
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
                shareButton
                webLink
            }
        } else {
            ToolbarItem(placement: .bottomBar) { shareButton }
            ToolbarSpacer(.flexible, placement: .bottomBar)
            ToolbarItem(placement: .bottomBar) { webLink }
        }
    }

    private var shareButton: some View {
        Button(action: share) {
            if isPreparingShare {
                ProgressView()
            } else {
                Label("Teilen", systemImage: "square.and.arrow.up")
            }
        }
        .disabled(model?.mail == nil || isPreparingShare)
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

    private func share() {
        guard let model else { return }
        isPreparingShare = true
        Task {
            defer { isPreparingShare = false }
            do throws(ArchiveError) {
                sharedFile = SharedFile(url: try await model.messageFile())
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
    @State private var showsAllRecipients = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(mail.displaySubject)
                .font(.title2.bold())
                .textSelection(.enabled)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .top, spacing: 12) {
                StampView(address: mail.correspondent, size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    // On one line if possible: a hyphen at the end of a line looks like a part of the address.
                    Text(mail.from)
                        .font(.callout.weight(.semibold))
                        .lineLimit(showsAllRecipients ? nil : 1)
                        .minimumScaleFactor(0.7)
                        .textSelection(.enabled)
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
        }
        .padding(.top, 8)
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

/// A sheet of paper with the file type on it.
private struct FileIcon: View {
    let name: String

    var body: some View {
        let type = name.split(separator: ".").dropFirst().last.map { $0.prefix(4).uppercased() } ?? ""
        Text(verbatim: type)
            .font(.system(size: 11, weight: .bold))
            .minimumScaleFactor(0.7)
            .foregroundStyle(.white)
            .padding(.bottom, 7)
            .frame(width: 36, height: 44, alignment: .bottom)
            .background(type == "PDF" ? Color(red: 0.70, green: 0.22, blue: 0.16) : Color(red: 0.36, green: 0.40, blue: 0.45),
                        in: .rect(cornerRadius: 6))
            .accessibilityHidden(true)
    }
}

/// Explains why images inside the text are missing, if they are.
private struct MissingImages: View {
    let model: MailModel

    var body: some View {
        switch model.imageState {
        case .complete:
            EmptyView()
        case .loading:
            Label { Text("Bilder werden geladen …") } icon: { ProgressView() }
                .font(.subheadline)
                .foregroundStyle(.secondary)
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
