#if os(macOS)
import SwiftUI

// MARK: - PadTestReveal
// Shows rumble buttons only while testing and keeps their space.
struct PadTestReveal<Controls: View>: View {
    let on: Bool
    var hint: String?
    @ViewBuilder let controls: Controls
    @State private var mounted = false
    @State private var open = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        ZStack {
            if let hint {
                Label(hint, systemImage: "hand.tap")
                    .font(.geist(13, .semibold, relativeTo: .callout))
                    .padding(.horizontal, 16).padding(.vertical, 9)
                    .glassBackground(Capsule())
                    .opacity(on ? 0 : 1)
                    .scaleEffect(on && !reduced ? 0.8 : 1)
                    .animation(.smooth(duration: 0.28).delay(on ? 0 : 0.3), value: on)
                    .accessibilityHidden(on)
            }
            if mounted {
                glass.environment(\.padTestOpen, open)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 68)
        .task(id: on) {
            if on {
                mounted = true
                try? await Task.sleep(for: .milliseconds(40))
                if !Task.isCancelled { open = true }
            } else {
                open = false
                try? await Task.sleep(for: .milliseconds(620))
                if !Task.isCancelled { mounted = false }
            }
        }
    }

    @ViewBuilder private var glass: some View {
        if #available(macOS 26, *) {
            GlassEffectContainer(spacing: 10) { controls }
        } else {
            controls
        }
    }
}

private struct PadTestDrop: ViewModifier {
    let index: Int
    @Environment(\.padTestOpen) private var open
    @Environment(\.accessibilityReduceMotion) private var reduced

    func body(content: Content) -> some View {
        content
            .scaleEffect(open || reduced ? 1 : 0.35)
            .offset(x: open || reduced ? 0 : CGFloat(-38 * index))
            .opacity(open ? 1 : 0)
            .animation(
                open
                    ? .spring(response: 0.5, dampingFraction: 0.76).delay(Double(index) * 0.045)
                    : .smooth(duration: 0.3).delay(Double(max(0, 7 - index)) * 0.025),
                value: open)
    }
}

extension EnvironmentValues {
    @Entry var padTestOpen = true
}

extension View {
    func padTestDrop(_ index: Int) -> some View { modifier(PadTestDrop(index: index)) }
}
// End: PadTestReveal
#endif
