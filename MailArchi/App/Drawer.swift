import SwiftUI

/// A panel that slides in from the left, on top of the content. The system has this only where there is room for
/// columns.
struct Drawer<Panel: View, Content: View>: View {
    @Binding var isOpen: Bool
    /// False where the same swipe already leads back.
    let opensWithSwipe: Bool
    @ViewBuilder let panel: Panel
    @ViewBuilder let content: Content

    @State private var width: CGFloat = 360
    /// The part of the screen to the left of the safe area.
    @State private var margin: CGFloat = 0
    /// How far a finger has moved the panel.
    @State private var drag: CGFloat = 0

    /// The way the panel takes until it is out of sight.
    private var way: CGFloat { width + margin }
    /// How much of the panel is in sight, from 0 to 1.
    private var share: CGFloat { min(max((isOpen ? 1 : 0) + drag / way, 0), 1) }

    private let variant = UserDefaults.standard.integer(forKey: "drawer")

    var body: some View {
        if variant == 4 { split } else { joined }
    }

    private var split: some View {
        content
            .accessibilityHidden(isOpen)
            .onGeometryChange(for: CGFloat.self) { min($0.size.width - 56, 360) } action: { width = $0 }
            .gesture(pan(isEnabled: opensWithSwipe && !isOpen))
            .overlay {
                if share > 0 {
                    ZStack(alignment: .leading) {
                        shade
                        panel
                            .frame(width: width)
                            .background { surface }
                            .offset(x: (share - 1) * way)
                    }
                    .gesture(pan(isEnabled: isOpen))
                }
            }
    }

    private func pan(isEnabled: Bool) -> SidewaysPan {
        SidewaysPan(isEnabled: isEnabled, goesRight: !isOpen) { distance in
            drag = distance
        } onEnd: { distance in
            withAnimation(.snappy) {
                isOpen = distance > (isOpen ? -way : way) / 2
                drag = 0
            }
        }
    }

    private var joined: some View {
        content
            .accessibilityHidden(isOpen)
            .onGeometryChange(for: CGFloat.self) { min($0.size.width - 56, 360) } action: { width = $0 }
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.leading } action: { margin = $0 }
            .overlay {
                if share > 0 { shade }
            }
            .overlay(alignment: .leading) {
                if share > 0 {
                    panel
                        .frame(width: width)
                        .background { surface }
                        .offset(x: (share - 1) * way)
                        .transition(.offset(x: -way))
                        .accessibilityAction(.escape, close)
                }
            }
            .gesture(pan(isEnabled: variant == 5 ? !isOpen : isOpen || opensWithSwipe))
    }

    @ViewBuilder private var tappable: some View {
        if variant == 2 {
            Color.black.contentShape(.rect).onTapGesture(perform: close)
        } else {
            Button(action: close) { Color.black }.buttonStyle(.plain)
        }
    }

    private var shade: some View {
        tappable
            .ignoresSafeArea()
            .opacity(share * 0.35)
            .accessibilityLabel("Schließen")
    }

    /// In dark mode, it is lighter than the screen below, like a sheet.
    private var surface: some View {
        UnevenRoundedRectangle(bottomTrailingRadius: 32, topTrailingRadius: 32)
            .fill(Color(.secondarySystemBackground))
            .ignoresSafeArea()
    }

    private func close() {
        withAnimation(.snappy) { isOpen = false }
    }
}

/// Follows a finger that moves to one side. A `DragGesture` would take part in scrolling up and down as well.
private struct SidewaysPan: UIGestureRecognizerRepresentable {
    let isEnabled: Bool
    /// Whether it starts with a move to the right or to the left.
    let goesRight: Bool
    let onMove: (CGFloat) -> Void
    /// Gets the distance the finger was heading for.
    let onEnd: (CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) {
        pan.isEnabled = isEnabled
        context.coordinator.goesRight = goesRight
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        let distance = pan.translation(in: pan.view).x
        switch pan.state {
        case .began, .changed: onMove(distance)
        case .ended: onEnd(distance + pan.velocity(in: pan.view).x * 0.2)
        case .cancelled, .failed: onEnd(0)
        default: break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var goesRight = true

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y) && (velocity.x > 0) == goesRight
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            UserDefaults.standard.integer(forKey: "drawer") == 3
        }

        /// A finger can also slide along these to choose something.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var view = touch.view
            while let current = view {
                if current is UITabBar || current is UISegmentedControl { return false }
                view = current.superview
            }
            return true
        }

        /// Filters that are scrolled out of sight come back first.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRequireFailureOf other: UIGestureRecognizer) -> Bool {
            canScrollBack(with: other) == true
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            canScrollBack(with: other) == false
        }

        /// Nil if the recognizer doesn't scroll to the side at all.
        private func canScrollBack(with recognizer: UIGestureRecognizer) -> Bool? {
            guard let view = recognizer.view as? UIScrollView, recognizer === view.panGestureRecognizer,
                  view.contentSize.width > view.bounds.width else { return nil }
            return view.contentOffset.x > -view.adjustedContentInset.left
        }
    }
}
