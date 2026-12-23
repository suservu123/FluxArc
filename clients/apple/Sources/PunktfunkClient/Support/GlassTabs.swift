// GlassTabs.swift — a pill of tabs whose selection is ONE glass capsule that slides (and, on
// macOS 26, morphs) from tab to tab, plus `dsReveal`, which lets text and controls fade, un-blur
// and rise into place. Both honour Reduce Motion. Liquid Glass symbols are OS-26-only, so the
// glass branch sits behind `#available` here, like the rest of the app's glass (GlassStyle.swift).
import PunktfunkKit
import SwiftUI

extension DS {
    struct TabItem<ID: Hashable>: Identifiable {
        let id: ID
        let title: LocalizedStringResource
        let symbol: String
    }

    struct GlassTabs<ID: Hashable>: View {
        let items: [TabItem<ID>]
        @Binding var selection: ID
        /// Only the chosen tab shows its title; the others are icons. For a bar wider than its window.
        var compact = false
        /// Extra height, above and below, that still counts as the tab.
        private static var slack: CGFloat { 4 }
        @Namespace private var glassSpace
        @State private var frames: [ID: CGRect] = [:]
        @State private var hovered: ID?
        private let space = "dsGlassTabs"
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            if #available(iOS 26, macOS 26, tvOS 26, *) { glassBar } else { plainBar }
        }

        /// The selection is a liquid drop: two glass blobs chase the chosen tab on springs of
        /// different speed. In between they stretch apart, and inside one GlassEffectContainer
        /// their edges melt into each other, then settle into a single capsule.
        @available(iOS 26, macOS 26, tvOS 26, *)
        private var glassBar: some View {
            let target = (frames[selection] ?? .zero).insetBy(dx: 0, dy: frames[selection] == nil ? 0 : Self.slack)
            // The glass layer sits UNDER the labels: a tinted blob drawn over the text hides it.
            return ZStack(alignment: .topLeading) {
                GlassEffectContainer(spacing: 44) {
                    ZStack(alignment: .topLeading) {
                        blob(target, tint: 0.38, spring: .spring(response: 0.30, dampingFraction: 0.76))
                        blob(target, tint: 0.55, spring: .spring(response: 0.18, dampingFraction: 0.66))
                        hoverDrop
                    }
                }
                HStack(spacing: 0) {
                    ForEach(items) { item in
                        tab(item).onGeometryChange(for: CGRect.self) {
                            $0.frame(in: .named(space))
                        } action: { frames[item.id] = $0 }
                        .padStop(radius: 16) { hovered = $0 ? item.id : nil }
                        .onHover { inside in
                            if inside { hovered = item.id }
                        }
                    }
                }
                .animation(reduceMotion ? nil : DS.pop, value: selection)
            }
            .coordinateSpace(name: space)
            #if os(macOS)
            .clearWhenPointerLeaves(watching: hovered != nil) { hovered = nil }
            #endif
        }

        @available(iOS 26, macOS 26, tvOS 26, *)
        private func blob(_ r: CGRect, tint: Double, spring: Animation) -> some View {
            Color.clear
                .frame(width: r.width, height: r.height)
                .glassEffect(.regular.tint(DS.accentStrong.opacity(tint)), in: Capsule())
                .offset(x: r.minX, y: r.minY)
                .opacity(r.width > 0 ? 1 : 0)
                .animation(reduceMotion ? nil : spring, value: selection)
        }

        /// A clear drop that chases the pointer along the bar and melts into the selection.
        @available(iOS 26, macOS 26, tvOS 26, *)
        private var hoverDrop: some View {
            // With the pointer elsewhere it flies home and melts into the selection.
            let r = (frames[hovered ?? selection] ?? .zero).insetBy(dx: 0, dy: frames[hovered ?? selection] == nil ? 0 : Self.slack)
            return Color.clear
                .frame(width: r.width, height: r.height)
                .glassEffect(.regular.tint(.white.opacity(0.14)), in: Capsule())
                .offset(x: r.minX, y: r.minY)
                .animation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.66), value: r)
        }

        private var plainBar: some View {
            HStack(spacing: 4) {
                ForEach(items) { item in
                    tab(item).background {
                        if item.id == selection {
                            Capsule().fill(DS.accentStrong.opacity(0.6))
                                .matchedGeometryEffect(id: "selected", in: glassSpace)
                        }
                    }
                }
            }
            .padding(3)
            .background(Capsule().fill(.white.opacity(0.06)))
            .animation(reduceMotion ? nil : DS.pop, value: selection)
        }

        private func tab(_ item: TabItem<ID>) -> some View {
            Button {
                selection = item.id
            } label: {
                Label(item.title, systemImage: item.symbol)
                    .labelStyle(TabLabel(stacked: compact))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(item.id == selection ? 1 : 0.62))
                    .scaleEffect(hovered == item.id && !reduceMotion ? 1.14 : 1)
                    .animation(.spring(response: 0.24, dampingFraction: 0.55), value: hovered)
                    .padding(.horizontal, compact ? 0 : 16)
                    .frame(width: compact ? 74 : nil)
                    .padding(.vertical, 5 + Self.slack)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    /// Icon beside its title, or above it in a small caption where width is short.
    private struct TabLabel: LabelStyle {
        let stacked: Bool

        func makeBody(configuration: Configuration) -> some View {
            if stacked {
                VStack(spacing: 2) {
                    configuration.icon.font(.system(size: 15, weight: .semibold)).frame(height: 18)
                    configuration.title.font(.system(size: 10, weight: .medium)).lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            } else {
                HStack(spacing: 6) { configuration.icon; configuration.title }
            }
        }
    }

    /// Fades in, un-blurs and rises into place when it appears; `delay` staggers siblings.
    struct Reveal: ViewModifier {
        let delay: Double
        @State private var shown = false
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        func body(content: Content) -> some View {
            let on = shown || reduceMotion
            content
                .opacity(on ? 1 : 0)
                .blur(radius: on ? 0 : 8)
                .offset(y: on ? 0 : 10)
                .onAppear { withAnimation(.smooth(duration: 0.55).delay(delay)) { shown = true } }
        }
    }
}

extension View {
    func dsReveal(_ delay: Double = 0) -> some View { modifier(DS.Reveal(delay: delay)) }
}

#if os(macOS)
/// Grows the window's content out of the place that was clicked to open it.
struct PopFromClick: NSViewRepresentable {
    func makeNSView(context: Context) -> Probe { Probe() }
    func updateNSView(_ view: Probe, context: Context) {}

    final class Probe: NSView {
        private var observers: [NSObjectProtocol] = []
        private var open = false

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            guard let window else { return }
            let center = NotificationCenter.default
            observers = [
                center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.pop() }
                },
                center.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.open = false }
                },
            ]
            if window.isKeyWindow { pop() }
            let close = window.standardWindowButton(.closeButton)
            close?.target = self
            close?.action = #selector(shrinkAndClose)
        }

        @objc private func shrinkAndClose() {
            guard let window, let content = window.contentView,
                  !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
                self.window?.close()
                return
            }
            content.wantsLayer = true
            let x = content.bounds.midX, y = content.bounds.midY
            var small = CATransform3DMakeTranslation(x, y, 0)
            small = CATransform3DScale(small, 0.55, 0.55, 1)
            small = CATransform3DTranslate(small, -x, -y, 0)
            let shrink = CABasicAnimation(keyPath: "transform")
            shrink.toValue = small
            shrink.duration = 0.18
            shrink.timingFunction = CAMediaTimingFunction(name: .easeIn)
            shrink.fillMode = .forwards
            shrink.isRemovedOnCompletion = false
            content.layer?.add(shrink, forKey: "shrink")
            NSAnimationContext.runAnimationGroup({
                $0.duration = 0.18
                window.animator().alphaValue = 0
            }, completionHandler: {
                MainActor.assumeIsolated {
                    window.close()
                    content.layer?.removeAnimation(forKey: "shrink")
                    window.alphaValue = 1
                }
            })
        }

        private func pop() {
            guard !open, let window, let content = window.contentView else { return }
            open = true
            guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
            content.wantsLayer = true
            var from = content.convert(window.convertPoint(fromScreen: NSEvent.mouseLocation), from: nil)
            from.x = min(max(from.x, 0), content.bounds.width)
            from.y = min(max(from.y, 0), content.bounds.height)
            var small = CATransform3DMakeTranslation(from.x, from.y, 0)
            small = CATransform3DScale(small, 0.35, 0.35, 1)
            small = CATransform3DTranslate(small, -from.x, -from.y, 0)
            let grow = CASpringAnimation(keyPath: "transform")
            grow.fromValue = small
            grow.toValue = CATransform3DIdentity
            grow.damping = 22
            grow.stiffness = 260
            grow.duration = grow.settlingDuration
            content.layer?.add(grow, forKey: "popFromClick")
            window.alphaValue = 0
            NSAnimationContext.runAnimationGroup { $0.duration = 0.18; window.animator().alphaValue = 1 }
        }
    }
}

/// The app's name in the title bar, drawn as its own drop instead of the plain window title.
struct BrandTitle: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(macOS 15, *) {
            content.toolbar(removing: .title).toolbar {
                ToolbarItem(placement: .navigation) {
                    Text("FluxArc")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(LinearGradient(
                            colors: [.white, .cyan], startPoint: .leading, endPoint: .trailing))
                        .padding(.horizontal, 10)
                        .fixedSize()
                }
            }
        } else {
            content
        }
    }
}
#endif
