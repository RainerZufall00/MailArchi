import MailArchiKit
import SwiftUI

extension View {
    /// Adds the search field. While the user types, recent searches cover the screen.
    ///
    /// `request` is what the screen shows. A new search keeps its filters and replaces its words.
    /// With `isTyping`, the keyboard is open from the start. `onEnd` runs when the user has searched or cancelled.
    func archiveSearch(in request: SearchRequest, placement: ArchiveSearch.Placement, isTyping: Bool = false,
                       onSearch: @escaping (SearchRequest) -> Void, onEnd: @escaping () -> Void = {}) -> some View {
        modifier(ArchiveSearch(request: request, placement: placement, onSearch: onSearch, onEnd: onEnd, isTyping: isTyping))
    }
}

struct ArchiveSearch: ViewModifier {
    enum Placement {
        /// Within reach of the thumb, on the iPhone. Only for screens without a tab bar, which would cover it.
        case bottom
        case sidebar
    }

    @Environment(Archive.self) private var archive
    let request: SearchRequest
    let placement: Placement
    let onSearch: (SearchRequest) -> Void
    let onEnd: () -> Void

    @State private var text = ""
    @State var isTyping: Bool

    func body(content: Content) -> some View {
        content
            // Lists have no background of their own everywhere, so the screen would shine through the suggestions.
            .opacity(isTyping ? 0 : 1)
            .overlay {
                if isTyping {
                    SearchSuggestions(text: text, exactRequest: exactRequest, filters: request, onSearch: search)
                }
            }
            .searchable(text: $text, isPresented: $isTyping,
                        placement: placement == .sidebar ? .sidebar : .automatic, prompt: "Alte Mails durchsuchen")
            .onSubmit(of: .search) { search(exactRequest) }
            .onChange(of: isTyping) { if !isTyping { onEnd() } }
            .toolbar {
                if placement == .bottom {
                    DefaultToolbarItem(kind: .search, placement: .bottomBar)
                }
            }
    }

    private var exactRequest: SearchRequest {
        var new = request
        new.text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        new.sender = nil
        return new
    }

    private func search(_ new: SearchRequest) {
        archive.remember(new)
        // The words move into the filters above the results, where they can be changed one by one.
        text = ""
        isTyping = false
        onSearch(new)
    }
}

/// Looks like the search field. It stands above the tab bar, where the system has no place for a real one.
struct SearchFieldButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Alte Mails durchsuchen", systemImage: "magnifyingglass")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .padding(.horizontal, 16)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .padding(.horizontal, 28)
        .padding(.bottom, 8)
    }
}

private struct SearchSuggestions: View {
    @Environment(Archive.self) private var archive
    let text: String
    let exactRequest: SearchRequest
    /// The filters of the screen, which also apply to a sentence.
    let filters: SearchRequest
    let onSearch: (SearchRequest) -> Void

    @State private var isThinking = false
    @State private var hasFailed = false

    var body: some View {
        List {
            if exactRequest.text.isEmpty {
                if archive.recentSearches.isEmpty {
                    tips
                } else {
                    Section("Letzte Suchen") {
                        ForEach(archive.recentSearches, id: \.self) { request in
                            Button { onSearch(request) } label: {
                                Label { Text(request.label).lineLimit(1) } icon: { Image(systemName: "clock").foregroundStyle(.secondary) }
                            }
                            .foregroundStyle(.primary)
                        }
                        .onDelete(perform: archive.forgetSearches)
                    }
                }
            } else {
                if SentenceSearch.isAvailable, text.split(separator: " ").count > 1 {
                    sentenceButton
                        .listRowSeparator(.hidden)
                }
                Button { onSearch(exactRequest) } label: {
                    Label("Genau diese Wörter suchen", systemImage: "text.magnifyingglass")
                }
                .foregroundStyle(.primary)
            }
        }
        .listStyle(.plain)
        .onChange(of: text) { hasFailed = false }
    }

    private var sentenceButton: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: searchSentence) {
                HStack(spacing: 14) {
                    if isThinking {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "sparkles").font(.title2)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Als Satz verstehen").font(.headline)
                        Text("Findet Absender, Stichwort und Zeitraum. Der Satz bleibt auf dem Gerät.").font(.footnote)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: 22))
            .disabled(isThinking)
            if hasFailed {
                Text("Der Satz ließ sich nicht auswerten. Versuch es mit einzelnen Wörtern.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var tips: some View {
        Section("So findest du mehr") {
            Text("Alle Wörter müssen in der Mail vorkommen. „Rechnung“ findet auch „Rechnungen“.")
            if SentenceSearch.isAvailable {
                Text("Oder schreib einen ganzen Satz: „Rechnung von Hellstrom letzten Sommer“.")
            }
            Text("**from:** und **to:** suchen in der Adresse, **subject:** und **body:** in Betreff und Text.")
        }
        .foregroundStyle(.secondary)
        .listRowSeparator(.hidden)
    }

    private func searchSentence() {
        isThinking = true
        Task {
            defer { isThinking = false }
            do {
                var new = try await SentenceSearch.request(for: text)
                new.accountId = filters.accountId
                new.folder = filters.folder
                new.direction = filters.direction
                onSearch(new)
            } catch {
                hasFailed = true
            }
        }
    }
}
