import MailArchiKit
import SwiftUI

/// The picture on top of a page of the tour, drawn with the app's own parts and invented mails.
struct TourPicture: View {
    let page: TourPage

    var body: some View {
        Group {
            switch page {
            case .welcome: WelcomePicture()
            case .search: SearchPicture()
            case .sentences: SentencePicture()
            case .reading: ReadingPicture()
            case .overview: OverviewPicture()
            case .safety: SafetyPicture()
            }
        }
        .padding(16)
        .frame(height: 270)
        .frame(maxWidth: .infinity)
        .background(Color.accentSoft, in: .rect(cornerRadius: 32))
        // It is a picture: it doesn't grow with the type, and the text below says the same.
        .dynamicTypeSize(.large)
        .accessibilityHidden(true)
    }
}

/// The logo, with stamps that fly out of it.
private struct WelcomePicture: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isOpen = false

    private let stamps: [(address: String, offset: CGSize, angle: Double)] = [
        ("petra@mailbox.example", CGSize(width: -112, height: -58), -14), ("post@hellstrom.example", CGSize(width: 108, height: -66), 11),
        ("post@bahnreise.example", CGSize(width: -96, height: 62), 9), ("post@radhaus.example", CGSize(width: 118, height: 48), -8)
    ]

    var body: some View {
        ZStack {
            ForEach(stamps, id: \.address) { stamp in
                StampView(address: stamp.address, size: 54)
                    .rotationEffect(.degrees(stamp.angle))
                    .offset(isOpen ? stamp.offset : .zero)
            }
            Image(.logo)
                .resizable()
                .frame(width: 112, height: 112)
                .clipShape(.rect(cornerRadius: 26, style: .continuous))
                .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
        }
        .onAppear {
            withAnimation(reduceMotion ? nil : .spring(duration: 0.8, bounce: 0.35).delay(0.2)) { isOpen = true }
        }
    }
}

private struct SearchPicture: View {
    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").fontWeight(.semibold)
                Text("Rechnung").frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(height: 44)
            .background(Color.accentFill, in: .capsule)
            HStack(spacing: 8) {
                PictureChip("Hellstrom", symbol: "person")
                PictureChip("Letztes Jahr", symbol: "calendar")
            }
            VStack(spacing: 6) {
                MailRow(mail: invoice(month: 8), hasDateAbove: false)
                Divider()
                MailRow(mail: invoice(month: 7), hasDateAbove: false)
            }
            .modifier(Paper())
        }
        .frame(maxWidth: 400)
    }

    /// An invoice from last year.
    private func invoice(month: Int) -> MailSummary {
        let year = MailDate.calendar.component(.year, from: .now) - 1
        let day = MailDate.calendar.date(from: DateComponents(year: year, month: month, day: 28)) ?? .now
        return MailSummary(id: month, accountId: 1, subject: String(localized: "Ihre Rechnung"), from: "rechnung@hellstrom.example",
                           to: "", sentDate: MailDate(day), hasAttachments: true, folderName: "")
    }
}

private struct SentencePicture: View {
    var body: some View {
        VStack(spacing: 14) {
            Text("„Rechnung von Hellstrom letzten Sommer“")
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .modifier(Paper())
            Image(systemName: "sparkles")
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 50, height: 50)
                .background(Color.accentFill, in: .circle)
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    PictureChip("Hellstrom", symbol: "person")
                    PictureChip("Rechnung", symbol: "textformat")
                }
                PictureChip("Letzter Sommer", symbol: "calendar")
            }
        }
    }
}

private struct ReadingPicture: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                StampView(address: "werkstatt@radhaus.example")
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ihr Fahrrad ist fertig").font(.headline)
                    Text(verbatim: "werkstatt@radhaus.example").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            ForEach([270, 245, 160], id: \.self) { width in
                Capsule().fill(.fill).frame(maxWidth: width, maxHeight: 8)
            }
            HStack(spacing: 12) {
                FileIcon(name: "rechnung.xml")
                Image(systemName: "arrow.right").foregroundStyle(.secondary)
                FileIcon(name: "rechnung.pdf")
                Text("Rechnung").font(.subheadline.weight(.semibold))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(Paper())
        .frame(maxWidth: 400)
    }
}

private struct OverviewPicture: View {
    private let bars: [(incoming: CGFloat, outgoing: CGFloat)] = [
        (52, 14), (40, 18), (66, 12), (58, 22), (74, 16), (48, 10), (62, 24), (86, 18), (70, 14), (78, 26), (92, 20), (64, 18)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                legend("Empfangen", color: .chartIncoming)
                legend("Gesendet", color: .chartOutgoing)
            }
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(bars.indices, id: \.self) { index in
                    VStack(spacing: 2) {
                        RoundedRectangle(cornerRadius: 3).fill(Color.chartOutgoing).frame(height: bars[index].outgoing)
                        RoundedRectangle(cornerRadius: 3).fill(Color.chartIncoming).frame(height: bars[index].incoming)
                    }
                    .opacity(index == bars.count - 2 ? 1 : 0.5)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .modifier(Paper())
        .frame(maxWidth: 400)
    }

    private func legend(_ label: LocalizedStringKey, color: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(label).font(.subheadline.weight(.semibold))
        }
    }
}

private struct SafetyPicture: View {
    var body: some View {
        HStack(spacing: 22) {
            symbol("airplane", size: 62)
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 64))
                .foregroundStyle(.white)
                .frame(width: 128, height: 128)
                .background(Color.accentFill, in: .circle)
            symbol("faceid", size: 62)
        }
    }

    private func symbol(_ name: String, size: CGFloat) -> some View {
        Image(systemName: name)
            .font(.system(size: size * 0.45))
            .foregroundStyle(.tint)
            .frame(width: size, height: size)
            .background(Color(.secondarySystemGroupedBackground), in: .circle)
    }
}

// MARK: - Parts

private struct PictureChip: View {
    let label: LocalizedStringKey
    let symbol: String

    init(_ label: LocalizedStringKey, symbol: String) {
        self.label = label
        self.symbol = symbol
    }

    var body: some View {
        Label { Text(label) } icon: { Image(systemName: symbol).imageScale(.small) }
            .labelStyle(.titleAndIcon)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.tint)
            .padding(.horizontal, 13)
            .frame(height: 34)
            .background(Color(.secondarySystemGroupedBackground), in: .capsule)
    }
}

private struct Paper: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 18))
    }
}
