import MailArchiKit
import SwiftUI

/// What lies on the far left on every device: the overview, the newest mails and the folders of all accounts, as
/// sections of a list. What a row does is up to the list.
struct MailboxSections<Row: View>: View {
    @ViewBuilder let row: (Place.Page, MailboxLabel) -> Row

    var body: some View {
        Section {
            row(.overview, MailboxLabel(title: Text("Überblick"), symbol: "chart.bar"))
            row(.mails(SearchRequest()), MailboxLabel(title: Text("Neueste Mails"), symbol: "archivebox"))
        }
        FolderSections { folder, label in row(.mails(folder), label) }
    }
}

/// The folder trees of all accounts, as sections of a list.
struct FolderSections<Row: View>: View {
    @Environment(Archive.self) private var archive
    @ViewBuilder let row: (SearchRequest, MailboxLabel) -> Row

    var body: some View {
        if let problem = archive.folderProblem, archive.folders.isEmpty {
            ProblemView(explanation: problem.explanation, retry: archive.loadFolders)
                .listRowBackground(Color.clear)
        }
        ForEach(archive.accounts) { account in
            AccountSection(account: account, folders: archive.folders[account.id] ?? [], row: row)
        }
    }
}

/// The folders of an account. Its header folds them away.
///
/// Not an `OutlineGroup`: in the sidebar of the iPad, a tap on a folder with subfolders would only unfold it, and
/// its own mails would be out of reach.
private struct AccountSection<Row: View>: View {
    @Environment(Archive.self) private var archive
    let account: MailAccount
    let folders: [FolderNode]
    let row: (SearchRequest, MailboxLabel) -> Row

    private var unfolded: Set<FolderNode.ID> { archive.unfoldedFolders[account.id, default: []] }

    var body: some View {
        let isUnfolded = !archive.foldedAccounts.contains(account.id)
        Section {
            if isUnfolded {
                ForEach(folders.rows(unfolded: unfolded)) { line in
                    row(SearchRequest(accountId: account.id, folder: line.folder.fullPath), label(for: line))
                        // One arrow per row is enough.
                        .navigationLinkIndicatorVisibility(line.folder.children.isEmpty ? .automatic : .hidden)
                }
            }
        } header: {
            AccountHeader(account: account, isUnfolded: isUnfolded) {
                withAnimation { archive.fold(account.id, isUnfolded) }
            }
        }
    }

    private func label(for line: FolderRow) -> MailboxLabel {
        MailboxLabel(title: Text(FolderName.display(line.folder.name)), symbol: FolderName.symbol(for: line.folder.name),
                     count: line.folder.countIncludingChildren, depth: line.depth,
                     isUnfolded: line.folder.children.isEmpty ? nil : isUnfolded(line.folder))
    }

    private func isUnfolded(_ folder: FolderNode) -> Binding<Bool> {
        Binding {
            unfolded.contains(folder.id)
        } set: { isUnfolded in
            if isUnfolded {
                archive.unfoldedFolders[account.id, default: []].insert(folder.id)
            } else {
                archive.unfoldedFolders[account.id, default: []].remove(folder.id)
            }
        }
    }
}

struct MailboxLabel: View {
    let title: Text
    let symbol: String
    var count: Int?
    /// How many folders this one lies in.
    var depth = 0
    /// Only for folders with subfolders.
    var isUnfolded: Binding<Bool>?

    var body: some View {
        HStack(spacing: 0) {
            Label { title } icon: { Image(systemName: symbol).foregroundStyle(.tint) }
                .padding(.leading, CGFloat(depth) * 20)
            Spacer(minLength: 8)
            if let count {
                Text(count, format: .number).foregroundStyle(.secondary)
            }
            if let isUnfolded { arrow(isUnfolded) }
        }
    }

    private func arrow(_ isUnfolded: Binding<Bool>) -> some View {
        Button {
            withAnimation { isUnfolded.wrappedValue.toggle() }
        } label: {
            UnfoldingArrow(isUnfolded: isUnfolded.wrappedValue)
                .frame(width: 28, height: 36, alignment: .trailing)
                .contentShape(.rect)
        }
        // Without a style of its own, the button would react to taps on the whole row.
        .buttonStyle(.borderless)
        // Easy to hit, but the row stays as high as the others.
        .padding(.vertical, -8)
        .accessibilityLabel(isUnfolded.wrappedValue ? "Unterordner ausblenden" : "Unterordner zeigen")
    }
}

private struct UnfoldingArrow: View {
    let isUnfolded: Bool

    var body: some View {
        Image(systemName: "chevron.forward")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.tint)
            .rotationEffect(.degrees(isUnfolded ? 90 : 0))
    }
}

private struct AccountHeader: View {
    let account: MailAccount
    let isUnfolded: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    // Not `.primary`: in a header, that is only the darkest of its greys.
                    Text(account.name)
                        .font(.title3.bold())
                        .foregroundStyle(Color(.label))
                    Text(account.emailAddress)
                        .font(.footnote)
                        .foregroundStyle(Color(.secondaryLabel))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                UnfoldingArrow(isUnfolded: isUnfolded)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .textCase(nil)
        .accessibilityValue(isUnfolded ? "Ausgeklappt" : "Eingeklappt")
        .accessibilityAddTraits(.isHeader)
    }
}
