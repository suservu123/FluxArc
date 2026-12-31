#if os(macOS)
import AppKit

// MARK: - PadDrop
// Drop-down panel that a controller can open and move in.
@MainActor
final class PadDrop {
    private static func spill(_ rect: CGRect) -> CGFloat { rect.height < 100 ? 3 : 6 }

    private var view: NSView?
    private var moving = false
    var isRow = false

    private func place(_ rect: CGRect, in window: NSWindow) -> (NSView, CGRect)? {
        guard let root = window.contentView?.superview else { return nil }
        let spill = max(Self.spill(rect), (30 - min(rect.width, rect.height)) / 2)
        return (root, root.convert(window.convertFromScreen(rect), from: nil).insetBy(dx: -(isRow ? 7 : spill), dy: -spill)
            .intersection(root.bounds.insetBy(dx: 1, dy: 1)))
    }

    func flow(to rect: CGRect, in window: NSWindow, radius: CGFloat) {
        guard let (root, target) = place(rect, in: window), !target.isNull else { return hide() }
        let drop = view?.superview === root ? view! : make(in: root, at: target)
        root.addSubview(drop, positioned: .above, relativeTo: nil)
        drop.setValue(radius + Self.spill(rect), forKey: "cornerRadius")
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
                    animation.timingFunction = CAMediaTimingFunction(controlPoints: 0.25, 1.5, 0.45, 1)
                    drop.animator().frame = target
                } completionHandler: {
                    MainActor.assumeIsolated { self.moving = false }
                }
            }
        }
    }

    func follow(_ rect: CGRect, in window: NSWindow) {
        guard !moving, let view, let (root, target) = place(rect, in: window), view.superview === root,
              !target.isNull, view.frame != target else { return }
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
// End: PadDrop

// MARK: - DropGlass
// Glass background of that panel.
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

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
// End: DropGlass
#endif
