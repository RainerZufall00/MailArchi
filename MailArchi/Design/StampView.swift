import MailArchiKit
import SwiftUI

/// A sender as a small postage stamp: two letters on a colour that is always the same for them.
struct StampView: View {
    private let monogram: Monogram
    @ScaledMetric private var size: CGFloat

    /// Dark enough for white letters, in light and dark mode.
    private static let colors: [Color] = [
        Color(red: 0.65, green: 0.25, blue: 0.16), Color(red: 0.48, green: 0.24, blue: 0.42), Color(red: 0.04, green: 0.40, blue: 0.44),
        Color(red: 0.49, green: 0.34, blue: 0.04), Color(red: 0.23, green: 0.34, blue: 0.58), Color(red: 0.18, green: 0.39, blue: 0.27)
    ]

    init(address: String, size: CGFloat = 40) {
        monogram = Monogram(address: address)
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
    }

    var body: some View {
        // Letters grow with the type, but a stamp must not push the subject off the screen.
        let side = min(size, 64)
        Text(verbatim: monogram.letters)
            .font(.system(size: side * 0.37, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: side, height: side)
            .background(Self.colors[monogram.colorIndex], in: StampShape())
            .accessibilityHidden(true)
    }
}

/// A square with the perforated edge of a stamp.
nonisolated struct StampShape: Shape {
    var holesPerSide = 5

    func path(in rect: CGRect) -> Path {
        let corners = [
            CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)
        ]
        let radius = rect.width / CGFloat(holesPerSide) * 0.27
        var path = Path()
        path.move(to: corners[0])
        for side in 0..<4 {
            let from = corners[side], to = corners[(side + 1) % 4]
            for hole in 0..<holesPerSide {
                let position = (CGFloat(hole) + 0.5) / CGFloat(holesPerSide)
                let center = CGPoint(x: from.x + (to.x - from.x) * position, y: from.y + (to.y - from.y) * position)
                path.addRelativeArc(center: center, radius: radius, startAngle: .degrees(180 + 90 * Double(side)), delta: .degrees(-180))
            }
            path.addLine(to: to)
        }
        path.closeSubpath()
        return path
    }
}

#Preview {
    HStack {
        ForEach(["rechnung@hellstrom.example", "petra@mailbox.org", "news@deutsche-bahn.example"], id: \.self) {
            StampView(address: $0, size: 60)
        }
    }
}
