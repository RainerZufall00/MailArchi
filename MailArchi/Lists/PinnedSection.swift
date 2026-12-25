import MailArchiKit
import SwiftUI

/// The searches the user has pinned, as a section of a list. What a row does is up to the list.
struct PinnedSection<Row: View>: View {
    @Environment(Archive.self) private var archive
    @ViewBuilder let row: (SearchRequest, MailboxLabel) -> Row

    var body: some View {
        if !archive.pinnedSearches.isEmpty {
            Section {
                ForEach(archive.pinnedSearches, id: \.self) { request in
                    row(request, MailboxLabel(title: Text(archive.label(for: request)), symbol: "pin"))
                        // Not a swipe: on the iPhone, that closes the mailboxes.
                        .contextMenu {
                            Button("Suche nicht mehr merken", systemImage: "pin.slash") {
                                withAnimation { archive.pin(request, false) }
                            }
                        }
                }
            } header: {
                Text("Gemerkte Suchen")
                    .font(.title3.bold())
                    .foregroundStyle(Color(.label))
                    .textCase(nil)
            }
        }
    }
}
