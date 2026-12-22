// The drop around a library cover: it grows the cover under the pointer and flows to the next one.
#if os(macOS)
import SwiftUI

private struct CoverFrame: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

private struct CoverItem: ViewModifier {
    @State private var over = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(over && !reduceMotion ? 1.045 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: over)
            // Only the hovered cover publishes where it is.
            .anchorPreference(key: CoverFrame.self, value: .bounds) { over ? $0 : nil }
            .onHover { over = $0 }
            .onDisappear { over = false }
    }
}

private struct CoverRim: View {
    let target: CGRect?
    let radius: CGFloat
    @State private var last = CGRect.zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let r = (target ?? last).insetBy(dx: -8, dy: -10)
        RoundedRectangle(cornerRadius: radius + 8, style: .continuous)
            .strokeBorder(
                LinearGradient(colors: [.white.opacity(0.85), .white.opacity(0.2), .white.opacity(0.6)],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: 3)
            .background(RoundedRectangle(cornerRadius: radius + 8, style: .continuous).fill(.white.opacity(0.1)))
            .shadow(color: .white.opacity(0.35), radius: 8)
            .frame(width: max(r.width, 0), height: max(r.height, 0))
            .position(x: r.midX, y: r.midY)
            .opacity(target == nil ? 0 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.68), value: r)
            .animation(.easeOut(duration: 0.18), value: target == nil)
            .onChange(of: target) { _, new in if let new { last = new } }
            .allowsHitTesting(false)
    }
}

extension View {
    func coverDropItem() -> some View { modifier(CoverItem()) }

    func coverDropHost(radius: CGFloat) -> some View {
        overlayPreferenceValue(CoverFrame.self) { anchor in
            GeometryReader { proxy in CoverRim(target: anchor.map { proxy[$0] }, radius: radius) }
        }
    }
}
#endif
