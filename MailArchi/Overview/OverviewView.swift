import Charts
import MailArchiKit
import SwiftUI

/// The archive in numbers.
struct OverviewView: View {
    @Environment(Archive.self) private var archive
    let onShow: (SearchRequest) -> Void

    var body: some View {
        let model = archive.overview
        List {
            if let error = model.error {
                Section {
                    Label { Text(error.explanation.title) } icon: { Image(systemName: error.explanation.symbol) }
                        .font(.headline)
                    Text(error.explanation.advice).foregroundStyle(.secondary)
                }
            }
            if let overview = model.overview {
                Section {
                    Totals(overview: overview)
                        .listRowBackground(Color.clear)
                        // The row has round corners, which would cut into the text without some space below.
                        .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 16, trailing: 4))
                }
                Section {
                    MonthChart(months: overview.months, onShow: onShow)
                }
                Section("Konten") {
                    ForEach(overview.accounts) { AccountRow(entry: $0) }
                }
            } else if model.isLoading {
                Label { Text("Mails werden gezählt …") } icon: { ProgressView() }
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Überblick")
        .refreshable { await model.load(everything: true) }
        .task { await model.load() }
    }
}

private struct Totals: View {
    let overview: Overview
    @ScaledMetric(relativeTo: .largeTitle) private var headlineSize = 54

    var body: some View {
        ViewThatFits(in: .horizontal) {
            // One line on the iPad.
            HStack(alignment: .lastTextBaseline, spacing: 48) {
                headline.layoutPriority(1)
                HStack(spacing: 24) { details }
            }
            VStack(alignment: .leading, spacing: 12) {
                headline
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 12) { details }
                    VStack(alignment: .leading, spacing: 8) { details }
                }
            }
        }
    }

    private var headline: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 10) { headlineTexts }
            VStack(alignment: .leading) { headlineTexts }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var headlineTexts: some View {
        Text(overview.stats.emails, format: .number)
            .font(.system(size: headlineSize, weight: .bold))
            .fixedSize()
        Text("Mails im Archiv")
            .foregroundStyle(.secondary)
            .fixedSize()
    }

    @ViewBuilder
    private var details: some View {
        detail(overview.incoming, "empfangen")
        detail(overview.outgoing, "gesendet")
        detail(overview.stats.attachments, "Anhänge")
    }

    private func detail(_ count: Int, _ label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(count, format: .number).font(.title3.weight(.semibold))
            Text(label).font(.subheadline).foregroundStyle(.secondary)
        }
        .fixedSize()
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Mails per month. A tap on a bar shows its number and leads to its mails.
private struct MonthChart: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let months: [Overview.Month]
    let onShow: (SearchRequest) -> Void
    @State private var tapped: Date?

    /// The current month until another one is tapped.
    private var selected: Overview.Month? {
        tapped.flatMap { date in months.last { $0.start <= date } } ?? months.last
    }

    var body: some View {
        let header = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout())
        VStack(alignment: .leading, spacing: 14) {
            header {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Mails pro Monat")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    if let selected {
                        HStack(alignment: .firstTextBaseline, spacing: 7) {
                            Text(selected.count, format: .number)
                                .font(.title2.bold())
                                .contentTransition(.numericText())
                            Text(selected.period.label)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let selected {
                    Button("Mails zeigen") { onShow(SearchRequest(period: selected.period)) }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .tint(.accentColor)
                        .fontWeight(.semibold)
                }
            }
            chart
        }
        .padding(.vertical, 6)
        .sensoryFeedback(.selection, trigger: selected?.start)
    }

    private var chart: some View {
        let isWide = horizontalSizeClass == .regular
        return Chart(months) { month in
            BarMark(x: .value("Monat", month.start, unit: .month, calendar: MailDate.calendar), y: .value("Mails", month.count),
                    width: .ratio(isWide ? 0.45 : 0.6))
                .cornerRadius(4)
                .foregroundStyle(month.id == selected?.id ? Color.accentColor : Color.chartBar)
                .accessibilityLabel(month.period.label)
                .accessibilityValue(Text("\(month.count) Mails"))
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .month, calendar: MailDate.calendar)) { _ in
                AxisValueLabel(format: Date.FormatStyle(timeZone: .gmt).month(isWide ? .abbreviated : .narrow), centered: true)
            }
        }
        .chartYAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
        .chartGesture { chart in
            SpatialTapGesture().onEnded { tap in
                withAnimation(.snappy) { tapped = chart.value(atX: tap.location.x) }
            }
        }
        .frame(height: isWide ? 320 : 170)
    }
}

private struct AccountRow: View {
    let entry: Overview.AccountCount

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.account.name).font(.headline)
                Text(entry.account.emailAddress)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 1) {
                Text(entry.count, format: .number).monospacedDigit()
                Group {
                    if let synced = entry.account.lastSynced {
                        Text("Stand \(synced.formatted(.relative(presentation: .named)))")
                    } else {
                        Text("Noch nie abgeglichen")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
