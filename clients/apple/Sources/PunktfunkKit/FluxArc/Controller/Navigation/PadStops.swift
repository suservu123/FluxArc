import SwiftUI

// MARK: - PadStopMath
// Geometry: which element is next in a direction.
public enum PadStopMath {
    public enum Direction { case up, down, left, right }

    public static func next(from: CGRect, _ direction: Direction, among rects: [CGRect]) -> Int? {
        var best: (index: Int, score: CGFloat)?
        for (index, rect) in rects.enumerated() {
            let dx = rect.midX - from.midX, dy = rect.midY - from.midY
            let gapX = max(0, rect.minX - from.maxX, from.minX - rect.maxX)
            let gapY = max(0, rect.minY - from.maxY, from.minY - rect.maxY)
            let (along, gap, off): (CGFloat, CGFloat, CGFloat) = switch direction {
            case .up: (dy, gapX, abs(dx))
            case .down: (-dy, gapX, abs(dx))
            case .left: (-dx, gapY, abs(dy))
            case .right: (dx, gapY, abs(dy))
            }
            guard along > 8, gap == 0 || direction == .up || direction == .down else { continue }
            let score = along + gap * 2 + off * 0.05
            if score < (best?.score ?? .infinity) { best = (index, score) }
        }
        return best?.index
    }

    public static func under(_ point: CGPoint, among rects: [CGRect]) -> Int? {
        rects.indices.filter { rects[$0].contains(point) }
            .min { rects[$0].width * rects[$0].height < rects[$1].width * rects[$1].height }
    }
}
// End: PadStopMath

#if os(macOS)
import AppKit

// MARK: - PadStop
// One selectable element.
@MainActor
struct PadStop {
    let object: NSObject
    let window: NSWindow
    let scroll: NSScrollView?
    var control: NSObject?

    var marker: PadStopMarker.Marker? { object as? PadStopMarker.Marker }
    var rect: CGRect { Self.rect(of: object) }
    var isSlider: Bool { control.map { [.slider, .incrementor].contains(Self.role(of: $0)) } ?? false }
    var point: CGPoint {
        let target = marker?.row == true ? control.map(Self.rect(of:)) ?? rect : rect
        return CGPoint(x: target.midX, y: target.midY)
    }

    static func rect(of object: NSObject) -> CGRect {
        if let marker = object as? PadStopMarker.Marker {
            return marker.window?.convertToScreen(marker.convert(marker.bounds, to: nil)) ?? .zero
        }
        return (object as AnyObject).accessibilityFrame?() ?? .zero
    }

    static func role(of object: NSObject) -> NSAccessibility.Role? {
        (object as AnyObject).accessibilityRole?() ?? nil
    }
}
// End: PadStop

// MARK: - PadStops
// Registry of selectable elements and the current selection. Links: PadPointer.swift, PadDrop.swift.
@MainActor
public enum PadStops {
    fileprivate static let views = NSHashTable<NSView>.weakObjects()
    private static let drop = PadDrop()
    private static var selected: PadStop?
    private static var place = CGRect.zero
    static var aiming = false
    private static var wait = 0
    private static var page = "hosts"
    private static let store = "fluxarc.padStops"
    private static var last = UserDefaults.standard.dictionary(forKey: store) as? [String: String] ?? [:]
    private static var settle = 0
    private static var tries = 0
    private static var seen = CGPoint.zero
    private static var warped = CGPoint.zero
    private static var listening = false

    // MARK: - Selection state
    // Listeners, clearing, turning on and restoring the selection.
    static func listen(_ on: Bool) {
        guard listening != on else { return }
        listening = on
        NSApp.accessibilitySetValue(on, forAttribute: NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface"))
    }

    public static func clear() {
        drop.hide()
        selected?.marker?.chosen?(false)
        selected = nil
    }

    public static func turn(to page: String) {
        self.page = page
        clear()
        settle = 40
        tries = 20
    }

    private static func restore() -> Bool {
        let cards = stops().filter { $0.marker?.id != nil }
        guard let stop = cards.first(where: { $0.marker?.id == last[page] })
            ?? cards.max(by: { corner($0.rect) < corner($1.rect) }) else { return false }
        land(on: stop)
        return true
    }

    private static func corner(_ rect: CGRect) -> CGFloat { rect.maxY - rect.minX / 10 }
    // End: Selection state

    // MARK: - Following changes
    // Keeps the selection valid when the window or layout changes. Links: PadPointer.swift.
    static func follow() {
        if settle > 0 {
            settle -= 1
            if settle == 0, aiming, !restore(), tries > 0 {
                tries -= 1
                settle = 9
            }
            return
        }
        wait += 1
        let mouse = PadMouse.location
        let moved = mouse != seen && hypot(mouse.x - warped.x, mouse.y - warped.y) > 2
        if wait >= 9, moved || aiming {
            wait = 0
            seen = mouse
            if moved { aiming = false }
            let shown = stops()
            if !moved, let same = current(in: shown) {
                selected = same
            } else if let index = PadStopMath.under(mouse, among: shown.map(\.rect)) {
                if shown[index].object !== selected?.object { choose(shown[index]) }
            } else {
                clear()
            }
        }
        if let selected, !selected.rect.isEmpty {
            place = selected.rect
            drop.follow(place, in: selected.window)
        }
    }

    private static func current(in shown: [PadStop]) -> PadStop? {
        guard let selected else { return nil }
        return shown.first { $0.object === selected.object } ?? shown.first {
            let rect = $0.rect
            return $0.window === selected.window && hypot(rect.midX - place.midX, rect.midY - place.midY) < 4
        }
    }

    private static func choose(_ stop: PadStop) {
        clear()
        stop.marker?.chosen?(true)
        selected = stop
        let rect = stop.rect
        place = rect
        let round = abs(rect.width - rect.height) < 2
        drop.isRow = stop.marker?.row == true
        drop.flow(to: rect, in: stop.window, radius: stop.marker?.radius ?? (round ? rect.height / 2 : min(8, rect.height / 2)))
        if let id = stop.marker?.id, last[page] != id {
            last[page] = id
            UserDefaults.standard.set(last, forKey: store)
        }
    }

    public static func first() { if !restore() { move(nil) } }

    static var onSlider: Bool { aiming && selected?.isSlider == true }

    private static func toolbars(of window: NSWindow) -> [NSWindow] {
        guard window.styleMask.contains(.fullScreen) else { return [] }
        return NSApp.windows.filter {
            $0.isVisible && $0.screen == window.screen
                && NSStringFromClass(type(of: $0)).contains("ToolbarFullScreen")
        }
    }

    private static func isShown(_ view: NSView) -> Bool {
        guard !view.isHiddenOrHasHiddenAncestor else { return false }
        return sequence(first: view, next: \.superview).allSatisfy {
            $0.alphaValue > 0.05 && ($0.layer?.opacity ?? 1) > 0.05
        }
    }

    private static let roles: Set<NSAccessibility.Role> = [
        .button, .popUpButton, .menuButton, .checkBox, .radioButton, .slider, .incrementor,
        .textField, .textArea, .link, .disclosureTriangle, .comboBox, .colorWell,
    ]
    // End: Following changes

    // MARK: - Finding elements
    // Collects the elements that can be selected.
    private static func controls(
        in object: NSObject, scroll: NSScrollView? = nil, depth: Int = 0
    ) -> [(object: NSObject, scroll: NSScrollView?)] {
        let role = PadStop.role(of: object)
        guard depth < 60, role != .scrollBar else { return [] }
        if let role, roles.contains(role) {
            let enabled = (object as AnyObject).isAccessibilityEnabled?() ?? true
            let rect = PadStop.rect(of: object)
            return enabled && rect.width > 4 && rect.height > 4 ? [(object, scroll)] : []
        }
        let scroll = object as? NSScrollView ?? scroll
        var children = ((object as AnyObject).accessibilityChildren?() ?? nil ?? []).compactMap { $0 as? NSObject }
        if let table = object as? NSTableView {
            let rows = table.rows(in: table.visibleRect)
            children = (rows.location..<rows.location + rows.length)
                .compactMap { table.rowView(atRow: $0, makeIfNecessary: false) }
        } else if children.isEmpty, let view = object as? NSView {
            children = view.subviews
        }
        return children
            .flatMap { controls(in: $0, scroll: scroll, depth: depth + 1) }
    }

    private static func stops() -> [PadStop] {
        guard let window = NSApp.keyWindow else { return [] }
        let windows = [window] + toolbars(of: window)
        var found = window.contentView.map { controls(in: $0) } ?? []
        func search(_ view: NSView) {
            if view is NSSearchField { found += controls(in: view) } else { view.subviews.forEach(search) }
        }
        for window in windows {
            guard let content = window.contentView else { continue }
            if window !== windows[0] { search(content) }
            content.superview?.subviews.filter { $0 !== content }.forEach(search)
        }
        var marks: [PadStop] = []
        for case let view as PadStopMarker.Marker in views.allObjects {
            guard let home = windows.first(where: { $0 === view.window }), !view.bounds.isEmpty, isShown(view)
            else { continue }
            marks.append(PadStop(object: view, window: home, scroll: view.enclosingScrollView))
        }
        marks = marks.compactMap { mark in
            guard mark.marker?.row == true else { return mark }
            let box = mark.rect
            let inside = found.filter {
                let rect = PadStop.rect(of: $0.object)
                return box.contains(CGPoint(x: rect.midX, y: rect.midY))
            }
            guard inside.count == 1 else { return nil }
            var mark = mark
            mark.control = inside[0].object
            return mark
        }
        marks = marks.filter { mark in
            guard let control = mark.control else { return true }
            return !marks.contains {
                $0.control === control && $0.object !== mark.object && $0.rect.height < mark.rect.height
            }
        }
        let boxes = marks.map(\.rect)
        let free = found.filter {
            let rect = PadStop.rect(of: $0.object)
            return !boxes.contains { $0.contains(CGPoint(x: rect.midX, y: rect.midY)) }
        }
        return marks + free.map {
            PadStop(object: $0.object, window: window, scroll: $0.scroll, control: $0.object)
        }
    }
    // End: Finding elements

    // MARK: - Moving
    // Moves the selection with the d-pad or stick. Links: PadPointer.swift.
    static func move(_ direction: PadStopMath.Direction?) {
        settle = 0
        let shown = stops()
        let from = current(in: shown)
        if from == nil, direction != nil, restore() { return }
        if let from, from.isSlider, let control = from.control, direction == .left || direction == .right {
            let way = control as AnyObject
            _ = direction == .right ? way.accessibilityPerformIncrement?() : way.accessibilityPerformDecrement?()
            return
        }
        let rects = shown.map(\.rect)
        var index: Int?
        if let from, let direction {
            if direction == .up || direction == .down, let list = from.scroll {
                let own = shown.indices.filter { shown[$0].scroll === list }
                index = PadStopMath.next(from: from.rect, direction, among: own.map { rects[$0] }).map { own[$0] }
            }
            index = index ?? PadStopMath.next(from: from.rect, direction, among: rects)
        } else {
            index = rects.indices.max { corner(rects[$0]) < corner(rects[$1]) }
        }
        guard let index else { return }
        for other in shown { other.marker?.chosen?(false) }
        land(on: shown[index])
    }

    private static func land(on stop: PadStop) {
        var around = stop.scroll
        while let scroll = around, let list = scroll.documentView {
            let rect = list.convert(stop.window.convertFromScreen(stop.rect), from: nil)
            let room = min(60, max(0, (scroll.contentSize.height - rect.height) / 2))
            list.scrollToVisible(rect.insetBy(dx: -12, dy: -room))
            around = scroll.enclosingScrollView
        }
        warped = stop.point
        seen = warped
        PadMouse.warp(to: warped)
        choose(stop)
        aiming = true
        NSCursor.setHiddenUntilMouseMoves(true)
    }

    #if DEBUG
    public static func debugStops() -> [(object: NSObject, rect: CGRect, name: String)] {
        stops().map { stop in
            let role = stop.control.flatMap(PadStop.role(of:))?.rawValue ?? ""
            let label = (stop.control as AnyObject?)?.accessibilityLabel?() ?? ""
            let kind = stop.marker == nil ? role : stop.marker?.row == true ? "row:" + role : "card"
            return (stop.object, stop.rect, "\(kind) \(label ?? "")\(stop.marker?.id.map { "#" + $0 } ?? "")"
                + (stop.scroll == nil ? "" : " ~"))
        }
    }
    public static var debugSelected: NSObject? { selected?.object }
    public static func debugLand(on object: NSObject) {
        if let stop = stops().first(where: { $0.object === object }) { land(on: stop) }
    }
    public static func debugMove(_ direction: PadStopMath.Direction) { move(direction) }
    #endif
    // End: Moving
}
// End: PadStops

// MARK: - PadStopMarker
// SwiftUI modifiers .padStop and .padRow that register elements.
struct PadStopMarker: NSViewRepresentable {
    let radius: CGFloat
    let id: String?
    let row: Bool
    let chosen: ((Bool) -> Void)?

    final class Marker: NSView {
        var chosen: ((Bool) -> Void)?
        var radius: CGFloat = 18
        var id: String?
        var row = false
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    func makeNSView(context: Context) -> NSView {
        let view = Marker()
        PadStops.views.add(view)
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        guard let view = view as? Marker else { return }
        view.chosen = chosen
        view.radius = radius
        view.id = id
        view.row = row
    }
}
#endif

public extension View {
    @ViewBuilder func padStop(
        radius: CGFloat = 18, id: String? = nil, chosen: ((Bool) -> Void)? = nil
    ) -> some View {
        #if os(macOS)
        overlay(PadStopMarker(radius: radius, id: id, row: false, chosen: chosen))
        #else
        self
        #endif
    }

    @ViewBuilder func padRow() -> some View {
        #if os(macOS)
        overlay(PadStopMarker(radius: 8, id: nil, row: true, chosen: nil))
        #else
        self
        #endif
    }
}
// End: PadStopMarker
