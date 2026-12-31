import CoreGraphics

// MARK: - PadPointerMath
// Stick value to pointer speed.
public enum PadPointerMath {
    public static func move(stick: CGPoint) -> CGVector {
        func push(_ v: Double) -> Double { abs(v) < 0.12 ? 0 : v * abs(v) * 14 }
        return CGVector(dx: push(stick.x), dy: -push(stick.y))
    }
}
// End: PadPointerMath

#if os(macOS)
import AppKit
import GameController

// MARK: - PadMouse
// Posts mouse events to macOS.
@MainActor
public enum PadMouse {
    #if DEBUG
    public static var virtual: CGPoint?
    public static var frontToBack: [NSWindow] {
        (NSWindow.windowNumbers(options: []) ?? []).compactMap { NSApp.window(withWindowNumber: $0.intValue) }
    }
    #endif

    static var location: CGPoint {
        #if DEBUG
        if let virtual { return virtual }
        #endif
        return NSEvent.mouseLocation
    }

    static func warp(to point: CGPoint) {
        #if DEBUG
        if virtual != nil { return virtual = point }
        #endif
        guard let screen = NSScreen.screens.first else { return }
        CGWarpMouseCursorPosition(CGPoint(x: point.x, y: screen.frame.maxY - point.y))
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    static var window: NSWindow? {
        #if DEBUG
        if let virtual {
            return frontToBack.first { !$0.ignoresMouseEvents && $0.frame.contains(virtual) }
        }
        #endif
        return NSApp.window(withWindowNumber: NSWindow.windowNumber(at: location, belowWindowWithWindowNumber: 0))
    }
}
// End: PadMouse

// MARK: - PadTyping
// Whether a text field is being typed into. Links: PadStops.swift.
public enum PadTyping {
    case open, close, isOpen, press, delete, space
    case move(PadStopMath.Direction)
}
// End: PadTyping

// MARK: - PadPointer
// Turns the controller into pointer and keys inside the app. Links: PadStops.swift, InputKind.swift.
@MainActor
public final class PadPointer {
    public static let shared = PadPointer()

    public var isAllowed: () -> Bool = { true }
    public var testSheet = false
    public var testPage = false { didSet { if !testPage { setPageTest(false) } } }
    public private(set) var pageTesting = false
    public var onPageTest: ((Bool) -> Void)?
    private var testing: Bool { testSheet || pageTesting }
    public var typing: ((PadTyping) -> Bool)?
    private var yHeld = false

    // MARK: - Setup
    // Page test switch, connection and start of polling. Links: PadStops.swift.
    private func setPageTest(_ on: Bool) {
        guard pageTesting != on else { return }
        pageTesting = on
        armed = false
        PadStops.clear()
        onPageTest?(on)
    }
    public var back: (() -> Bool)?
    #if DEBUG
    public var simulated: GCExtendedGamepad?
    private var pad: GCExtendedGamepad? { simulated ?? connected }
    #else
    private var pad: GCExtendedGamepad? { connected }
    #endif
    private var connected: GCExtendedGamepad? {
        (GCController.current ?? GCController.controllers().first)?.extendedGamepad
    }
    private var backTicks = 0
    private static let testHold = 180
    private var dpadHeld = false
    private var timer: Timer?
    private var pressed = false
    private var aHeld = false
    private var xHeld = false
    private var menus = 0
    private var backHeld = false
    private var armed = false

    public func start() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 90, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        for (name, change) in [(NSMenu.didBeginTrackingNotification, 1), (NSMenu.didEndTrackingNotification, -1)] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { [weak self] _ in
                MainActor.assumeIsolated { if let self { self.menus = max(0, self.menus + change) } }
            }
        }
    }
    // End: Setup

    // MARK: - Polling
    // Runs every frame: reads the pad and decides what to do. Links: PadStops.swift, InputKind.swift.
    private func tick() {
        guard NSApp.isActive, isAllowed(), let pad
        else {
            if self.pad == nil { InputKind.shared.update { $0.unplugged() } }
            if pressed { pressed = false; post(.leftMouseUp) }
            armed = false
            PadStops.clear()
            PadStops.listen(false)
            return
        }
        PadStops.listen(true)
        noteInput(pad)
        var down = !testing && pad.buttonA.isPressed
        let heldTicks = backTicks
        backTicks = pad.buttonB.isPressed ? backTicks + 1 : 0
        let onTestPage = testPage && !testSheet
        if onTestPage, backTicks == Self.testHold { setPageTest(!pageTesting) }
        let back = testSheet ? backTicks >= 90
            : pageTesting ? false
            : onTestPage ? backTicks == 0 && (1..<Self.testHold).contains(heldTicks)
            : backTicks > 0
        if !armed {
            armed = !down && !back
            down = false
        }

        let move = PadPointerMath.move(
            stick: testing ? .zero : CGPoint(x: Double(pad.leftThumbstick.xAxis.value), y: Double(pad.leftThumbstick.yAxis.value)))
        if move != .zero {
            PadStops.aiming = false
            NSCursor.setHiddenUntilMouseMoves(false)
            let mouse = PadMouse.location
            let room = NSScreen.screens.reduce(CGRect.null) { $0.union($1.frame) }
            PadMouse.warp(to: CGPoint(x: min(max(mouse.x + move.dx, room.minX), room.maxX - 1),
                                      y: min(max(mouse.y - move.dy, room.minY + 1), room.maxY)))
            post(pressed ? .leftMouseDragged : .mouseMoved)
        }
        if !testing, armed, type(pad, down: down, back: back) { return }
        if down != aHeld, armed {
            aHeld = down
            if menus > 0, down {
                key(36, "\r")
            } else if down, PadStops.aiming {
                if !PadStops.onSlider { post(.leftMouseDown); post(.leftMouseUp) }
                openKeyboard()
            } else if down || pressed {
                pressed = down
                post(down ? .leftMouseDown : .leftMouseUp)
                if !down { openKeyboard() }
            }
        }
        let x = !testing && pad.buttonX.isPressed
        if x, !xHeld, armed, menus == 0 { post(.rightMouseDown); post(.rightMouseUp) }
        xHeld = x
        let scroll = testing ? 0 : Double(pad.rightThumbstick.yAxis.value)
        if abs(scroll) > 0.2,
           let wheel = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1,
                               wheel1: Int32(scroll * 24), wheel2: 0, wheel3: 0),
           let event = NSEvent(cgEvent: wheel) {
            if let (window, point) = underPointer(), let view = window.contentView?.hitTest(point) {
                view.scrollWheel(with: event)
            }
        }
        if menus == 0 { PadStops.follow() }
        let dpad = pad.dpad
        let direction: PadStopMath.Direction? = dpad.up.isPressed ? .up : dpad.down.isPressed ? .down
            : dpad.left.isPressed ? .left : dpad.right.isPressed ? .right : nil
        if let direction, !dpadHeld, armed, !testing {
            if menus > 0 {
                arrow(direction)
            } else {
                PadStops.move(direction)
                InputKind.shared.update { $0.pad(mouse: PadMouse.location) }
                post(.mouseMoved)
            }
        }
        dpadHeld = direction != nil
        if back != backHeld, armed {
            backHeld = back
            if back, menus > 0 || self.back?() != true { key(53, "\u{1B}") }
        }
    }
    // End: Polling

    // MARK: - Keyboard
    // Records the input kind and opens the on-screen keyboard. Links: InputKind.swift, PadStops.swift.
    private func noteInput(_ pad: GCExtendedGamepad) {
        let sticks = [pad.leftThumbstick, pad.rightThumbstick]
        let used = [pad.buttonA, pad.buttonB, pad.buttonX, pad.buttonY, pad.dpad.up, pad.dpad.down, pad.dpad.left, pad.dpad.right]
            .contains { $0.isPressed } || sticks.contains { hypot($0.xAxis.value, $0.yAxis.value) > 0.2 }
        let mouse = PadMouse.location
        InputKind.shared.update {
            if used { $0.pad(mouse: mouse) } else { $0.mouse(mouse, clicked: NSEvent.pressedMouseButtons != 0) }
        }
    }

    private func openKeyboard() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self, menus == 0, let window = NSApp.keyWindow,
                  let field = window.firstResponder as? NSTextView else { return }
            let rect = window.convertToScreen(field.convert(field.visibleRect, to: nil))
            if rect.insetBy(dx: -40, dy: -10).contains(PadMouse.location) { _ = typing?(.open) }
        }
    }

    private func type(_ pad: GCExtendedGamepad, down: Bool, back: Bool) -> Bool {
        guard let typing, typing(.isOpen) else { return false }
        let dpad = pad.dpad
        let direction: PadStopMath.Direction? = dpad.up.isPressed ? .up : dpad.down.isPressed ? .down
            : dpad.left.isPressed ? .left : dpad.right.isPressed ? .right : nil
        let x = pad.buttonX.isPressed, y = pad.buttonY.isPressed
        if let direction, !dpadHeld { _ = typing(.move(direction)) }
        if down, !aHeld { _ = typing(.press) }
        if x, !xHeld { _ = typing(.delete) }
        if y, !yHeld { _ = typing(.space) }
        if back, !backHeld { _ = typing(.close) }
        (dpadHeld, aHeld, xHeld, yHeld, backHeld) = (direction != nil, down, x, y, back)
        return true
    }
    // End: Keyboard

    // MARK: - Events
    // Finds what is under the pointer and posts clicks and keys. Links: PadStops.swift.
    private func underPointer() -> (NSWindow, NSPoint)? {
        guard let window = PadMouse.window else { return nil }
        let mouse = PadMouse.location
        return (window, window.convertPoint(fromScreen: mouse))
    }

    private func post(_ type: NSEvent.EventType) {
        guard let (window, point) = underPointer(),
              let event = NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: type == .mouseMoved ? 0 : 1,
                pressure: [.leftMouseDown, .leftMouseDragged, .rightMouseDown].contains(type) ? 1 : 0)
        else { return }
        NSApp.postEvent(event, atStart: false)
    }

    private func arrow(_ direction: PadStopMath.Direction) {
        let (code, scalar): (UInt16, Int) = switch direction {
        case .up: (126, NSUpArrowFunctionKey)
        case .down: (125, NSDownArrowFunctionKey)
        case .left: (123, NSLeftArrowFunctionKey)
        case .right: (124, NSRightArrowFunctionKey)
        }
        key(code, String(UnicodeScalar(scalar)!), [.function, .numericPad])
    }

    private func key(_ code: UInt16, _ text: String, _ flags: NSEvent.ModifierFlags = []) {
        guard let window = NSApp.keyWindow else { return }
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            if let event = NSEvent.keyEvent(
                with: type, location: .zero, modifierFlags: flags,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, characters: text, charactersIgnoringModifiers: text,
                isARepeat: false, keyCode: code) {
                NSApp.postEvent(event, atStart: false)
            }
        }
    }
    // End: Events
}
// End: PadPointer
#endif
