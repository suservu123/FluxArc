// Where the D-pad can take the pointer: views mark themselves with `.padStop()`, and a press
// jumps to the nearest one that way. The click and the hover glow are then the ordinary ones.

import SwiftUI

public enum PadStopMath {
    public enum Direction { case up, down, left, right }

    /// The nearest rect that way from `point` (screen coordinates, y up), preferring the straight
    /// line; nil when nothing lies that way.
    public static func next(from point: CGPoint, _ direction: Direction, among rects: [CGRect]) -> Int? {
        var best: (index: Int, score: CGFloat)?
        for (index, rect) in rects.enumerated() {
            let dx = rect.midX - point.x, dy = rect.midY - point.y
            let (along, across): (CGFloat, CGFloat) = switch direction {
            case .up: (dy, abs(dx))
            case .down: (-dy, abs(dx))
            case .left: (-dx, abs(dy))
            case .right: (dx, abs(dy))
            }
            guard along > 8 else { continue }
            let score = along + across * 2
            if score < (best?.score ?? .infinity) { best = (index, score) }
        }
        return best?.index
    }
}

#if os(macOS)
import AppKit

/// The D-pad's one choice on screen. A stop shows it its own way (its mouse-hover look, through
/// `chosen`); anything else, a plain AppKit control included, gets a grey hairline.
@MainActor
public enum PadStops {
    static let views = NSHashTable<NSView>.weakObjects()
    private static weak var selected: NSView?
    private static let drop = PadDrop()

    /// Drop the choice (the pointer moved on its own, or the pad left).
    public static func clear() {
        drop.hide()
        guard let view = selected else { return }
        show(view, false)
        selected = nil
    }

    /// Once a tick: the drop stays on its stop, and goes when the stop has left the screen.
    static func follow() {
        if let view = selected, view.window != nil { drop.follow(view) } else { drop.hide() }
    }

    /// Choose the top-left stop, so there is something to move from.
    public static func first() { move(nil) }

    /// The stop's own answer (a lift, a brightening); the frame around it is the drop.
    private static func show(_ view: NSView, _ on: Bool) {
        (view as? PadStopMarker.Marker)?.chosen?(on)
    }

    /// Marked views, then the controls of a window that marks none (Settings, a popover).
    private static func stops(in window: NSWindow) -> [NSView] {
        let marked = views.allObjects.filter { $0.window == window && !$0.bounds.isEmpty }
        let taken = marked.map { $0.convert($0.bounds, to: nil) }
        var controls: [NSView] = []
        func walk(_ view: NSView) {
            guard !view.isHiddenOrHasHiddenAncestor else { return }
            if let control = view as? NSControl {
                let box = control.convert(control.bounds, to: nil)
                let plainText = (control as? NSTextField).map { !$0.isEditable } ?? false
                if control.isEnabled, !plainText, !(control is NSScroller), !box.isEmpty,
                   !taken.contains(where: { $0.contains(CGPoint(x: box.midX, y: box.midY)) }) {
                    controls.append(control)
                }
                return
            }
            view.subviews.forEach(walk)
        }
        if let content = window.contentView { walk(content) }
        return marked + controls
    }

    static func move(_ direction: PadStopMath.Direction?) {
        guard let window = NSApp.keyWindow else { return }
        let shown = stops(in: window)
        // Left and right work a chosen slider instead of leaving it.
        if let slider = selected as? NSSlider, slider.window == window, direction == .left || direction == .right {
            let step = (slider.maxValue - slider.minValue) / 20
            slider.doubleValue += direction == .right ? step : -step
            slider.sendAction(slider.action, to: slider.target)
            warp(to: slider)
            return
        }
        let rects = shown.map { window.convertToScreen($0.convert($0.bounds, to: nil)) }
        let from = selected.flatMap { view in shown.firstIndex(of: view) }
            .map { CGPoint(x: rects[$0].midX, y: rects[$0].midY) }
        let index: Int?
        if let from, let direction {
            index = PadStopMath.next(from: from, direction, among: rects)
        } else {
            index = rects.indices.max { rects[$0].maxY - rects[$0].minX / 10 < rects[$1].maxY - rects[$1].minX / 10 }
        }
        guard let index else { return }
        let view = shown[index]
        view.scrollToVisible(view.bounds)
        warp(to: view)
        // Every other look goes off first, a hover the pointer left behind included.
        for other in shown { show(other, false) }
        clear()
        show(view, true)
        selected = view
        drop.flow(to: view, radius: (view as? PadStopMarker.Marker)?.radius ?? 8)
        NSCursor.setHiddenUntilMouseMoves(true)
    }

    /// Puts the pointer on `view` so that A clicks it (on a slider, on its knob: no jump).
    private static func warp(to view: NSView) {
        guard let window = view.window, let screen = NSScreen.screens.first else { return }
        let rect = window.convertToScreen(view.convert(view.bounds, to: nil))
        var x = rect.midX
        if let slider = view as? NSSlider, !slider.isVertical, slider.maxValue > slider.minValue {
            let part = (slider.doubleValue - slider.minValue) / (slider.maxValue - slider.minValue)
            x = rect.minX + rect.height / 2 + (rect.width - rect.height) * part
        }
        CGWarpMouseCursorPosition(CGPoint(x: x, y: screen.frame.maxY - rect.midY))
        CGAssociateMouseAndMouseCursorPosition(1)
    }
}

private struct PadStopMarker: NSViewRepresentable {
    let radius: CGFloat
    let chosen: ((Bool) -> Void)?

    final class Marker: NSView {
        var radius: CGFloat = 18
        var chosen: ((Bool) -> Void)?
        // Clicks pass through to the card underneath.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    func makeNSView(context: Context) -> Marker {
        let view = Marker()
        updateNSView(view, context: context)
        PadStops.views.add(view)
        return view
    }

    func updateNSView(_ view: Marker, context: Context) {
        view.radius = radius
        view.chosen = chosen
    }
}
#endif

public extension View {
    /// `chosen` shows the D-pad's choice the way the view shows a mouse over it.
    @ViewBuilder func padStop(radius: CGFloat = 18, chosen: ((Bool) -> Void)? = nil) -> some View {
        #if os(macOS)
        overlay(PadStopMarker(radius: radius, chosen: chosen))
        #else
        self
        #endif
    }
}
