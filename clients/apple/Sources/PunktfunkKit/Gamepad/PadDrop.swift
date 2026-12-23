// The D-pad's choice as one drop: it stretches from the old stop to the new one,
// then pulls itself together there.

#if os(macOS)
import AppKit

@MainActor
final class PadDrop {
    /// How far the glass stands out past what it holds.
    private static let spill: CGFloat = 6

    private var view: NSView?
    private var moving = false

    /// The stop's rect in the window's frame view, which holds title bar and content alike.
    private func rect(of stop: NSView) -> (NSView, CGRect)? {
        guard let root = stop.window?.contentView?.superview else { return nil }
        return (root, stop.convert(stop.bounds, to: root).insetBy(dx: -Self.spill, dy: -Self.spill))
    }

    func flow(to stop: NSView, radius: CGFloat) {
        guard let (root, target) = rect(of: stop) else { return hide() }
        let drop = view?.superview === root ? view! : make(in: root, at: target)
        root.addSubview(drop, positioned: .above, relativeTo: nil)
        drop.setValue(radius + Self.spill, forKey: "cornerRadius")
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, drop.frame != target else {
            drop.frame = target
            return
        }
        moving = true
        let stretched = drop.frame.union(target).insetBy(dx: 3, dy: 3)
        NSAnimationContext.runAnimationGroup { animation in
            animation.duration = 0.13
            animation.timingFunction = CAMediaTimingFunction(name: .easeIn)
            drop.animator().frame = stretched
        } completionHandler: {
            MainActor.assumeIsolated {
                NSAnimationContext.runAnimationGroup { animation in
                    animation.duration = 0.32
                    // Past the mark and back: the surface tension.
                    animation.timingFunction = CAMediaTimingFunction(controlPoints: 0.25, 1.5, 0.45, 1)
                    drop.animator().frame = target
                } completionHandler: {
                    MainActor.assumeIsolated { self.moving = false }
                }
            }
        }
    }

    /// Stays on its stop through scrolls and relayouts.
    func follow(_ stop: NSView) {
        guard !moving, let view, let (root, target) = rect(of: stop), view.superview === root,
              view.frame != target else { return }
        view.frame = target
    }

    func hide() {
        view?.removeFromSuperview()
        view = nil
        moving = false
    }

    private func make(in root: NSView, at frame: CGRect) -> NSView {
        hide()
        let drop = DropGlass(frame: frame)
        drop.alphaValue = 0
        root.addSubview(drop, positioned: .above, relativeTo: nil)
        NSAnimationContext.runAnimationGroup { $0.duration = 0.2; drop.animator().alphaValue = 1 }
        view = drop
        return drop
    }
}

/// A drop's rim with nothing in it: no glass effect, which bends and tints the art beneath.
private final class DropGlass: NSView {
    @objc var cornerRadius: CGFloat = 18 {
        didSet { layer?.cornerRadius = cornerRadius }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        guard let layer else { return }
        layer.cornerCurve = .continuous
        layer.cornerRadius = cornerRadius
        layer.borderWidth = 2
        layer.borderColor = NSColor(white: 1, alpha: 0.85).cgColor
        layer.shadowColor = NSColor.white.cgColor
        layer.shadowOffset = .zero
        layer.shadowRadius = 8
        layer.shadowOpacity = 0.45
    }

    required init?(coder: NSCoder) { nil }

    // Clicks pass through to what the drop is holding.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
#endif
