// Toolbar buttons that share one liquid drop. Plain SwiftUI inside a single toolbar item: the
// window's own toolbar views are never touched.
#if os(macOS)
import PunktfunkKit
import SwiftUI

struct DropBar<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var hovered: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) { content }
            .buttonStyle(DropButtonStyle())
            .labelStyle(.iconOnly)
            .environment(\.dropHover) { id, inside in
                if inside { hovered = id }
            }
            .environment(\.dropHovered, hovered)
            .backgroundPreferenceValue(DropFrames.self) { frames in
                GeometryReader { proxy in
                    let r = hovered.flatMap { frames[$0] }.map { proxy[$0] }
                    drops(r)
                }
            }
            .padding(.horizontal, 4)
            .clearWhenPointerLeaves(watching: hovered != nil) { hovered = nil }
            #if DROP_STRESS
            .task {
                let ids = ["tailnet", "arrange", "refresh", "add", "settings"]
                for n in 0..<600 {
                    let id = ids[(n * 7) % ids.count]
                    hovered = n % 11 == 0 ? nil : id
                    try? await Task.sleep(for: .milliseconds(20))
                }
                print("survived 600 moves"); exit(0)
            }
            #endif
    }

    /// Two blobs on springs of different speed: they stretch apart on the way and melt together.
    /// Nothing is drawn with the pointer away: hiding by opacity does not reach glass.
    @ViewBuilder private func drops(_ frame: CGRect?) -> some View {
        if let r = frame {
            if #available(macOS 26, *) {
                GlassEffectContainer(spacing: 30) {
                    ZStack(alignment: .topLeading) {
                        blob(r, spring: .spring(response: 0.48, dampingFraction: 0.72))
                        blob(r, spring: .spring(response: 0.26, dampingFraction: 0.6))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            } else {
                Capsule().fill(.white.opacity(0.14))
                    .frame(width: r.width, height: r.height)
                    .offset(x: r.minX, y: r.minY)
                    .animation(reduceMotion ? nil : .spring(response: 0.3), value: r)
            }
        }
    }

    @available(macOS 26, *)
    private func blob(_ r: CGRect, spring: Animation) -> some View {
        Color.clear
            .frame(width: r.width, height: r.height)
            .glassEffect(.regular.tint(.white.opacity(0.2)), in: Capsule())
            .offset(x: r.minX, y: r.minY)
            .animation(reduceMotion ? nil : spring, value: r)
    }
}

extension View {
    /// One button of a `DropBar`: the drop flows to it and it grows a little under the pointer.
    func dropItem(_ id: String, width: CGFloat = 36) -> some View {
        modifier(DropItem(id: id, width: width))
    }
}

private struct DropButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(minWidth: 36, minHeight: 32)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.55 : 1)
    }
}

private struct DropItem: ViewModifier {
    let id: String
    let width: CGFloat
    @Environment(\.dropHover) private var hover
    @Environment(\.dropHovered) private var hovered
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(hovered == id && !reduceMotion ? 1.18 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.55), value: hovered == id)
            .frame(width: width, height: 32)
            .contentShape(Rectangle())
            .padStop(radius: 16) { hover(id, $0) } // the D-pad reaches the toolbar too
            .anchorPreference(key: DropFrames.self, value: .bounds) { [id: $0] }
            .onHover { hover(id, $0) }
    }
}

private struct DropFrames: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension EnvironmentValues {
    @Entry var dropHover: (String, Bool) -> Void = { _, _ in }
    @Entry var dropHovered: String?
}

extension View {
    /// Calls `leave` once the pointer is outside this view, for where the hover-exit event is lost.
    func clearWhenPointerLeaves(watching: Bool, leave: @escaping () -> Void) -> some View {
        modifier(PointerWatch(watching: watching, leave: leave))
    }
}

private struct PointerWatch: ViewModifier {
    let watching: Bool
    let leave: () -> Void
    @State private var probe = Probe.Box()

    func body(content: Content) -> some View {
        content
            .background(Probe(box: probe))
            .task(id: watching) {
                while watching, !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(50))
                    guard let view = probe.view, let window = view.window else { continue }
                    let zone = window.convertToScreen(view.convert(view.bounds, to: nil))
                        .insetBy(dx: -6, dy: -8)
                    if !zone.contains(NSEvent.mouseLocation) {
                        leave()
                        return
                    }
                }
            }
    }

    /// An empty view of our own, only to know where this content is on screen.
    struct Probe: NSViewRepresentable {
        final class Box { weak var view: NSView? }
        let box: Box
        func makeNSView(context: Context) -> NSView { let v = NSView(); box.view = v; return v }
        func updateNSView(_ view: NSView, context: Context) {}
    }
}
#endif
