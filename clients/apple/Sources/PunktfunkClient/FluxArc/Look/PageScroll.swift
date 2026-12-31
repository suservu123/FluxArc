#if os(macOS)
import AppKit
import SwiftUI

// MARK: - PageScroll
// Controller scrolling of a page; one owner per scroll area.
struct PageScroll: ViewModifier {
    @MainActor final class Offsets {
        var y: [AnyHashable: CGFloat] = [:]
        let taken = NSHashTable<NSScrollView>.weakObjects()
    }

    let page: AnyHashable
    let offsets: Offsets
    @State private var more = false

    func body(content: Content) -> some View {
        content
            .background(Finder(page: page, offsets: offsets) { if more != $0 { more = $0 } })
            .padding(.bottom, 20)
            .overlay(alignment: .bottom) {
                Image(systemName: "chevron.compact.down")
                    .font(.system(size: 18, weight: .semibold)).foregroundStyle(.white.opacity(0.85))
                    .frame(height: 20)
                    .opacity(more ? 1 : 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }

    private struct Finder: NSViewRepresentable {
        let page: AnyHashable
        let offsets: Offsets
        let more: (Bool) -> Void

        func makeNSView(context: Context) -> Probe {
            let probe = Probe()
            (probe.page, probe.offsets) = (page, offsets)
            return probe
        }
        func updateNSView(_ view: Probe, context: Context) {
            view.more = more
        }
        static func dismantleNSView(_ view: Probe, coordinator: ()) { view.stop() }
    }

    final class Probe: NSView {
        var page: AnyHashable = 0
        var offsets: Offsets?
        var more: ((Bool) -> Void)?
        private weak var scroll: NSScrollView?
        private var observers: [NSObjectProtocol] = []
        private var restoring: CGFloat?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            stop()
            guard window != nil else { return }
            restoring = offsets?.y[page] ?? 0
            find(tries: 20)
        }

        func stop() {
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            offsets?.taken.remove(scroll)
            scroll = nil
        }

        private func find(tries: Int) {
            guard window != nil else { return }
            guard let found = nearest() else {
                if tries > 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) { [weak self] in self?.find(tries: tries - 1) } }
                return
            }
            scroll = found
            offsets?.taken.add(found)
            found.contentView.postsBoundsChangedNotifications = true
            found.contentView.postsFrameChangedNotifications = true
            found.documentView?.postsFrameChangedNotifications = true
            for (name, object) in [(NSView.boundsDidChangeNotification, found.contentView as NSView?),
                                   (NSView.frameDidChangeNotification, found.contentView),
                                   (NSView.frameDidChangeNotification, found.documentView)] {
                observers.append(NotificationCenter.default.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.moved() }
                })
            }
            moved()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.settle() }
        }

        private func settle() {
            guard restoring != nil, let scroll, let page = scroll.documentView else { return }
            restoring = max(0, min(restoring ?? 0, page.frame.height - scroll.contentView.bounds.height))
            moved()
        }

        private func nearest() -> NSScrollView? {
            let mine = convert(bounds, to: nil)
            var above = superview
            while let view = above {
                if let hit = Self.scrolls(in: view).first(where: { offsets?.taken.contains($0) != true && $0.convert($0.bounds, to: nil).intersects(mine) }) { return hit }
                above = view.superview
            }
            return nil
        }

        private static func scrolls(in view: NSView) -> [NSScrollView] {
            view.subviews.flatMap { ($0 as? NSScrollView).map { [$0] } ?? scrolls(in: $0) }
        }

        private func moved() {
            guard let scroll, let page = scroll.documentView else { return }
            let clip = scroll.contentView
            let last = page.frame.height - clip.bounds.height
            if let y = restoring {
                guard last >= y - 1 else { return report(last) }
                restoring = nil
                clip.scroll(to: CGPoint(x: clip.bounds.minX, y: y))
                scroll.reflectScrolledClipView(clip)
            }
            offsets?.y[self.page] = clip.bounds.minY
            report(last)
        }

        private func report(_ last: CGFloat) {
            let below = scroll.map { last - $0.contentView.bounds.minY > 24 } ?? false
            DispatchQueue.main.async { [weak self] in self?.more?(below) }
        }
    }
}
// End: PageScroll
#endif
