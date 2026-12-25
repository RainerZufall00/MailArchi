import MailArchiKit
import SwiftUI
import WidgetKit

/// Leads to the search and says how much is in the archive. It never shows anything from a mail, see `WidgetNumbers`.
@main
struct ArchiveWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "archive", provider: ArchiveProvider()) { entry in
            ArchiveWidgetView(numbers: entry.numbers)
                .widgetURL(AppLink.search.url)
                .containerBackground(Color.accentFill.gradient, for: .widget)
        }
        .configurationDisplayName("Mails suchen")
        .description("Führt direkt zur Suche und zeigt, wie viel in deinem Archiv steckt.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
    }
}

nonisolated struct ArchiveEntry: TimelineEntry {
    let date = Date.now
    /// Nil until the app has counted, and after signing out.
    let numbers: WidgetNumbers?
}

/// The app reloads the widget whenever it has counted. Nothing changes in between.
nonisolated struct ArchiveProvider: TimelineProvider {
    private static let example = WidgetNumbers(mails: 48_213, attachments: 9_764, counted: .now)

    func placeholder(in context: Context) -> ArchiveEntry {
        ArchiveEntry(numbers: Self.example)
    }

    func getSnapshot(in context: Context, completion: @escaping (ArchiveEntry) -> Void) {
        completion(ArchiveEntry(numbers: WidgetNumbers.load() ?? (context.isPreview ? Self.example : nil)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ArchiveEntry>) -> Void) {
        completion(Timeline(entries: [ArchiveEntry(numbers: WidgetNumbers.load())], policy: .never))
    }
}

private struct ArchiveWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let numbers: WidgetNumbers?

    var body: some View {
        if family == .accessoryCircular {
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "magnifyingglass").font(.title2.weight(.semibold))
            }
            .accessibilityLabel("Mails suchen")
        } else {
            VStack(alignment: .leading, spacing: 0) {
                if let numbers {
                    // On the small widget, everything leads to the search.
                    Link(destination: AppLink.overview.url) { row(of: numbers) }
                } else {
                    Text("Öffne MailArchi, dann stehen hier deine Zahlen.")
                        .font(.footnote)
                        .opacity(0.85)
                }
                Spacer(minLength: 8)
                searchField
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func row(of numbers: WidgetNumbers) -> some View {
        HStack(alignment: .top, spacing: 28) {
            number(numbers.mails, "Mails")
            if family == .systemMedium {
                number(numbers.attachments, "Anhänge")
                Text("Stand: \(numbers.counted, format: .dateTime.day().month())")
                    .font(.caption)
                    .opacity(0.85)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    private func number(_ value: Int, _ label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value, format: .number)
                .font(.title.bold())
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .contentTransition(.numericText())
            Text(label)
                .font(.footnote)
                .opacity(0.85)
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").fontWeight(.semibold)
            Text(family == .systemMedium ? "Alte Mails durchsuchen" : "Suchen").lineLimit(1)
        }
        .font(.subheadline.weight(.medium))
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
        .background(.white.opacity(0.2), in: .capsule)
        .widgetAccentable()
    }
}
