import MailArchiKit
import SwiftUI

/// The folders tab on the iPhone.
struct FoldersView: View {
    var body: some View {
        List {
            FolderSections { folder, label in
                NavigationLink(value: folder) { label }
            }
        }
        .navigationTitle("Ordner")
    }
}

/// The folder trees of all accounts, as sections of a list. What a row does is up to the list.
struct FolderSections<Row: View>: View {
    @Environment(Archive.self) private var archive
    @ViewBuilder let row: (SearchRequest, FolderLabel) -> Row
    @State private var problem: ArchiveError?

    var body: some View {
        if let problem, archive.folders.isEmpty {
            ProblemView(explanation: problem.explanation, retry: load)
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
        // Belongs to a row that is always there, because sections can't load anything themselves.
        Color.clear
            .frame(height: 0)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .task { await load() }
            .accessibilityHidden(true)
    }

    private func load() async {
        do {
            try await archive.loadFolders()
            problem = nil
        } catch {
            problem = error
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
