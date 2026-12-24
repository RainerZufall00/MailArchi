import Charts
import MailArchiKit
import SwiftUI

/// Received and sent mails per month or year. A tap on a bar shows its numbers and leads to its mails.
struct HistoryCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let model: OverviewModel
    let onShow: (SearchRequest) -> Void
    @State private var tapped: Period?

    /// The newest period until another one is tapped.
    private var selected: Period? {
        let periods = model.periods
        return tapped.flatMap { periods.contains($0) ? $0 : nil } ?? periods.last
    }

    var body: some View {
        Card {
            Picker("Zeitraum", selection: Binding { model.range.unit } set: { model.range = ChartRange($0) }) {
                Text("Monate").tag(ChartRange.Unit.month)
                Text("Jahre").tag(ChartRange.Unit.year)
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 360)
            header
            if let selected {
                let bar = model.bar(for: selected)
                HStack(spacing: 18) {
                    legend("Empfangen", color: .chartIncoming, count: bar?.incoming)
                    legend("Gesendet", color: .chartOutgoing, count: bar?.outgoing)
                }
            }
            chart
            pager
        }
        .sensoryFeedback(.selection, trigger: tapped)
        .task(id: model.range) { await model.loadBars() }
    }

    // MARK: Numbers

    private var header: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout())
        return layout {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(model.range.unit == .month ? "Mails pro Monat" : "Mails pro Jahr").font(.headline)
                    if model.isCountingBars { ProgressView().controlSize(.small) }
                }
                if let selected {
                    Text(selected.label).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let selected {
                Button("Mails zeigen") { onShow(SearchRequest(period: selected)) }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .tint(.accentColor)
                    .fontWeight(.semibold)
            }
        }
    }

    private func legend(_ label: LocalizedStringKey, color: Color, count: Int?) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 9, height: 9).accessibilityHidden(true)
            Text(label).foregroundStyle(.secondary)
            Text(verbatim: count?.formatted() ?? "–")
                .fontWeight(.semibold)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .font(.subheadline)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .combine)
    }

    // MARK: Chart

    /// Everything a bar shows. A chart only draws again when its data changes, not when a model it reads does.
    private struct Bar: Identifiable {
        let period: Period
        let incoming: Int
        let outgoing: Int
        let isSelected: Bool
        var id: Period { period }
        var start: Date { period.start ?? .distantPast }
        var opacity: Double { isSelected ? 1 : 0.5 }
    }

    private var bars: [Bar] {
        model.periods.map { period in
            let bar = model.bar(for: period)
            return Bar(period: period, incoming: bar?.incoming ?? 0, outgoing: bar?.outgoing ?? 0, isSelected: period == selected)
        }
    }

    private var chart: some View {
        let isWide = horizontalSizeClass == .regular
        let unit = model.range.unit.component
        let format = Date.FormatStyle(timeZone: .gmt)
        let axisFormat = model.range.unit == .year ? format.year() : format.month(isWide ? .abbreviated : .narrow)
        return Chart(bars) { bar in
            BarMark(x: .value("Zeitraum", bar.start, unit: unit, calendar: MailDate.calendar), y: .value("Mails", bar.incoming),
                    width: .ratio(isWide ? 0.45 : 0.6))
                .foregroundStyle(Color.chartIncoming)
                .opacity(bar.opacity)
                .cornerRadius(3)
                .accessibilityLabel(bar.period.label)
                .accessibilityValue(Text("\(bar.incoming) empfangen"))
            // Bars at the same place are stacked.
            BarMark(x: .value("Zeitraum", bar.start, unit: unit, calendar: MailDate.calendar), y: .value("Mails", bar.outgoing),
                    width: .ratio(isWide ? 0.45 : 0.6))
                .foregroundStyle(Color.chartOutgoing)
                .opacity(bar.opacity)
                .cornerRadius(3)
                .accessibilityLabel(bar.period.label)
                .accessibilityValue(Text("\(bar.outgoing) gesendet"))
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: unit, calendar: MailDate.calendar)) { _ in
                AxisValueLabel(format: axisFormat, centered: true)
            }
        }
        .chartYAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
        .chartGesture { chart in
            SpatialTapGesture().onEnded { tap in
                guard let date: Date = chart.value(atX: tap.location.x) else { return }
                withAnimation(.snappy) { tapped = model.periods.last { ($0.start ?? .distantPast) <= date } }
            }
        }
        .frame(height: isWide ? 260 : 170)
    }

    private var pager: some View {
        HStack {
            Button("Früher", systemImage: "chevron.left") { model.range.offset += 1 }
                .disabled(!model.canGoBack)
            Text(verbatim: rangeLabel)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
            Button("Später", systemImage: "chevron.right") { model.range.offset -= 1 }
                .disabled(model.range.offset == 0)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
    }

    private var rangeLabel: String {
        guard let first = model.periods.first?.start, let last = model.periods.last?.start else { return "" }
        return model.range.unit == .month ? "\(first.shortMonth) – \(last.shortMonth)" : "\(first.year) – \(last.year)"
    }
}
