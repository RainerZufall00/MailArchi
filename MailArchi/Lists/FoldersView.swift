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
            Section {
                OutlineGroup(archive.folders[account.id] ?? [], children: \.childrenIfAny) { folder in
                    row(SearchRequest(accountId: account.id, folder: folder.fullPath), FolderLabel(folder: folder))
                }
            } header: {
                AccountHeader(account: account)
            }
        }
    }
}

struct FolderLabel: View {
    let folder: FolderNode

    var body: some View {
        Label {
            Text(FolderName.display(folder.name))
        } icon: {
            Image(systemName: FolderName.symbol(for: folder.name)).foregroundStyle(.tint)
        }
        .badge(Text(folder.countIncludingChildren, format: .number))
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
