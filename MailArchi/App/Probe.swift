#if DEBUG
import SwiftUI

/// Notes what happens while printing. Only for one look, comes out again.
@Observable
final class Probe {
    static let shared = Probe()
    var lines: [String] = []
    private var start = ContinuousClock.now

    static func log(_ text: String) {
        if text == "start" { shared.start = .now }
        shared.lines.append("\(shared.start.duration(to: .now).formatted(.units(allowed: [.milliseconds]))) \(text)")
    }
}

struct ProbeView: View {
    var body: some View {
        VStack(alignment: .leading) {
            ForEach(Probe.shared.lines, id: \.self) { Text(verbatim: $0).font(.caption2.monospaced()) }
        }
        .background(.yellow.opacity(0.8))
        .allowsHitTesting(false)
    }
}
#endif
