import MailArchiKit
import SwiftUI

/// The folders tab on the iPhone.
struct FoldersView: View {
    @Environment(Archive.self) private var archive

    var body: some View {
        List {
            FolderSections { folder, label in
                NavigationLink(value: folder) { label }
            }
        }
        .navigationTitle("Ordner")
        .refreshable { await archive.loadFolders() }
        .loadsFolders()
    }
}

extension View {
    /// For lists with `FolderSections`, which can't load anything themselves.
    func loadsFolders() -> some View {
        modifier(FolderLoading())
    }
}

private struct FolderLoading: ViewModifier {
    @Environment(Archive.self) private var archive

    func body(content: Content) -> some View {
        content.task { await archive.loadFolders() }
    }
}

/// The folder trees of all accounts, as sections of a list. What a row does is up to the list.
struct FolderSections<Row: View>: View {
    @Environment(Archive.self) private var archive
    @ViewBuilder let row: (SearchRequest, FolderLabel) -> Row

    var body: some View {
        if let problem = archive.folderProblem, archive.folders.isEmpty {
            ProblemView(explanation: problem.explanation, retry: archive.loadFolders)
                .listRowBackground(Color.clear)
        }
        ForEach(archive.accounts) { account in
            FolderSection(account: account, folders: archive.folders[account.id] ?? [], row: row)
        }
    }
}

/// Not an `OutlineGroup`: in the sidebar of the iPad, a tap on a folder with subfolders would only unfold it, and
/// its own mails would be out of reach.
private struct FolderSection<Row: View>: View {
    @Environment(Archive.self) private var archive
    let account: MailAccount
    let folders: [FolderNode]
    let row: (SearchRequest, FolderLabel) -> Row

    private var unfolded: Set<FolderNode.ID> { archive.unfoldedFolders[account.id, default: []] }

    var body: some View {
        Section {
            ForEach(folders.rows(unfolded: unfolded)) { line in
                row(SearchRequest(accountId: account.id, folder: line.folder.fullPath),
                    FolderLabel(line: line, isUnfolded: isUnfolded(line.folder)))
                    // One arrow per row is enough.
                    .navigationLinkIndicatorVisibility(line.folder.children.isEmpty ? .automatic : .hidden)
            }
        } header: {
            AccountHeader(account: account)
        }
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

struct FolderLabel: View {
    let line: FolderRow
    @Binding var isUnfolded: Bool

    var body: some View {
        HStack(spacing: 0) {
            Label {
                Text(FolderName.display(line.folder.name))
            } icon: {
                Image(systemName: FolderName.symbol(for: line.folder.name)).foregroundStyle(.tint)
            }
            .padding(.leading, CGFloat(line.depth) * 20)
            Spacer(minLength: 8)
            Text(line.folder.countIncludingChildren, format: .number)
                .foregroundStyle(.secondary)
            if !line.folder.children.isEmpty { arrow }
        }
    }

    private var arrow: some View {
        Button {
            withAnimation { isUnfolded.toggle() }
        } label: {
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tint)
                .rotationEffect(.degrees(isUnfolded ? 90 : 0))
                .frame(width: 28, height: 36, alignment: .trailing)
                .contentShape(.rect)
        }
        // Without a style of its own, the button would react to taps on the whole row.
        .buttonStyle(.borderless)
        // Easy to hit, but the row stays as high as the others.
        .padding(.vertical, -8)
        .accessibilityLabel(isUnfolded ? "Unterordner ausblenden" : "Unterordner zeigen")
    }
}

private struct AccountHeader: View {
    let account: MailAccount

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(account.name)
                .font(.headline)
                .foregroundStyle(.primary)
            Text(account.emailAddress)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .textCase(nil)
    }
}
