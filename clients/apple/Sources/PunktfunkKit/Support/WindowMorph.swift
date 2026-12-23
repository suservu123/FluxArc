// A window that grows or shrinks in one smooth move. Resizing it frame by frame re-lays the
// screen at every step, which stutters; instead the window takes its new size at once and the
// render server slides its whole picture from the old rectangle to the new one, blurred while it
// moves so the stretching and the new layout are not seen.

#if os(macOS)
import AppKit
import CoreImage

@MainActor
public enum WindowMorph {
    static let duration = 0.55

    /// The layer transform that shows a layer filling `big` as if it filled `small` (screen rects).
    /// `anchor` is the layer's anchor point in its own units.
    nonisolated static func transform(small: CGRect, big: CGRect, anchor: CGPoint) -> CATransform3D {
        let sx = small.width / big.width, sy = small.height / big.height
        let shift = CATransform3DMakeTranslation(
            small.minX - big.minX - (1 - sx) * anchor.x * big.width,
            small.minY - big.minY - (1 - sy) * anchor.y * big.height, 0)
        return CATransform3DScale(shift, sx, sy, 1)
    }

    public static func resize(_ window: NSWindow, to frame: NSRect, animated: Bool) {
        let old = window.frame
        // The frame view holds the title bar and the content alike.
        guard animated, old != frame, let root = window.contentView?.superview, let layer = root.layer else {
            window.setFrame(frame, display: true)
            return
        }
        let growing = frame.width * frame.height > old.width * old.height
        let big = growing ? frame : old, small = growing ? old : frame
        let opaque = window.isOpaque, back = window.backgroundColor, shadow = window.hasShadow
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        if growing {
            window.setFrame(frame, display: true)
            root.layoutSubtreeIfNeeded()
        }
        let shrunk = transform(small: small, big: big, anchor: layer.anchorPoint)

        root.layerUsesCoreImageFilters = true
        let blur = CIFilter(name: "CIGaussianBlur", parameters: [kCIInputRadiusKey: 0])!
        blur.name = "morphBlur"
        layer.filters = [blur]

        // Quick off the mark, a long soft landing, no bounce.
        let ease = CAMediaTimingFunction(controlPoints: 0.22, 0.9, 0.24, 1)
        let move = CABasicAnimation(keyPath: "transform")
        move.fromValue = growing ? shrunk : CATransform3DIdentity
        move.toValue = growing ? CATransform3DIdentity : shrunk
        move.timingFunction = ease
        let soften = CAKeyframeAnimation(keyPath: "filters.morphBlur.inputRadius")
        soften.values = growing ? [0, 10, 6, 0] : [0, 26, 14, 0]
        soften.keyTimes = [0, 0.2, 0.55, 1]
        for animation in [move, soften] as [CAAnimation] {
            animation.duration = duration
            animation.fillMode = .forwards
            animation.isRemovedOnCompletion = false
        }

        CATransaction.begin()
        CATransaction.setCompletionBlock {
            MainActor.assumeIsolated {
                if !growing { window.setFrame(frame, display: true) }
                layer.removeAnimation(forKey: "move")
                layer.removeAnimation(forKey: "soften")
                layer.filters = nil
                window.isOpaque = opaque
                window.backgroundColor = back
                window.hasShadow = shadow
            }
        }
        layer.add(move, forKey: "move")
        layer.add(soften, forKey: "soften")
        CATransaction.commit()
    }
}
#endif
