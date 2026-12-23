// The controller as a mouse for the app's own screens, so the couch needs nothing else: the
// DualSense touchpad or the left stick moves the pointer, its click or A presses, the right stick
// scrolls and B is Esc. Events are posted inside this app only, so no Accessibility grant.
//
// The pad is polled, not observed: the stream's capture owns the value handlers.

import CoreGraphics

public enum PadPointerMath {
    /// One tick's pointer travel in points, y down. The pad reports exactly (0, 0) with no finger
    /// on it, so a touch or a lift must not read as a jump from or to the centre.
    public static func move(touch: CGPoint, last: CGPoint, stick: CGPoint) -> CGVector {
        var dx = 0.0, dy = 0.0
        if touch != .zero, last != .zero {
            dx = (touch.x - last.x) * 650
            dy = -(touch.y - last.y) * 400
        }
        // Squared past a dead zone: fine near the centre, quick at the rim.
        func push(_ v: Double) -> Double { abs(v) < 0.12 ? 0 : v * abs(v) * 14 }
        return CGVector(dx: dx + push(stick.x), dy: dy - push(stick.y))
    }
}

#if os(macOS)
import AppKit
import GameController

@MainActor
public final class PadPointer {
    public static let shared = PadPointer()

    /// Off while a stream takes the pad.
    public var isAllowed: () -> Bool = { true }
    /// The controller test is on screen: sticks, A and B are what is being tested, so only the
    /// touchpad stays a mouse, and B held for a second is Esc (a pad with no touchpad's way out).
    public var testing = false
    /// B on a screen that has a way back; false lets it be Esc.
    public var back: (() -> Bool)?
    private var backTicks = 0
    private var dpadHeld = false
    private var timer: Timer?
    private var lastTouch = CGPoint.zero
    private var pressed = false
    private var backHeld = false
    /// A button still down from the stream must be let go before it counts here.
    private var armed = false

    public func start() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 90, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        // Common modes: a menu or a drag runs its own loop.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func tick() {
        guard NSApp.isActive, isAllowed(),
              let pad = (GCController.current ?? GCController.controllers().first)?.extendedGamepad
        else {
            if pressed { pressed = false; post(.leftMouseUp) }
            lastTouch = .zero
            armed = false
            PadStops.clear() // no drop left floating over a stream
            return
        }
        var touch = CGPoint.zero
        var down = !testing && pad.buttonA.isPressed
        if let sense = pad as? GCDualSenseGamepad {
            touch = CGPoint(x: Double(sense.touchpadPrimary.xAxis.value), y: Double(sense.touchpadPrimary.yAxis.value))
            down = down || sense.touchpadButton.isPressed
        } else if let shock = pad as? GCDualShockGamepad {
            touch = CGPoint(x: Double(shock.touchpadPrimary.xAxis.value), y: Double(shock.touchpadPrimary.yAxis.value))
            down = down || shock.touchpadButton.isPressed
        }
        backTicks = pad.buttonB.isPressed ? backTicks + 1 : 0
        let back = testing ? backTicks >= 90 : backTicks > 0
        if !armed {
            armed = !down && !back
            down = false
        }

        let move = PadPointerMath.move(
            touch: touch, last: lastTouch,
            stick: testing ? .zero : CGPoint(x: Double(pad.leftThumbstick.xAxis.value), y: Double(pad.leftThumbstick.yAxis.value)))
        lastTouch = touch
        if move != .zero, let screen = NSScreen.screens.first {
            PadStops.clear()
            NSCursor.setHiddenUntilMouseMoves(false)
            let mouse = NSEvent.mouseLocation
            var target = CGPoint(x: mouse.x + move.dx, y: screen.frame.maxY - mouse.y + move.dy)
            let room = NSScreen.screens.reduce(CGRect.null) { $0.union($1.frame) }
            target.x = min(max(target.x, room.minX), room.maxX - 1)
            target.y = min(max(target.y, screen.frame.maxY - room.maxY), screen.frame.maxY - room.minY - 1)
            CGWarpMouseCursorPosition(target)
            CGAssociateMouseAndMouseCursorPosition(1) // a warp otherwise freezes the mouse briefly
            post(pressed ? .leftMouseDragged : .mouseMoved)
        }
        if down != pressed, armed {
            pressed = down
            post(down ? .leftMouseDown : .leftMouseUp)
        }
        let scroll = testing ? 0 : Double(pad.rightThumbstick.yAxis.value)
        if abs(scroll) > 0.2,
           let wheel = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1,
                               wheel1: Int32(scroll * 24), wheel2: 0, wheel3: 0),
           let event = NSEvent(cgEvent: wheel) {
            // A scroll goes to the view under the pointer, which a posted event can't name.
            if let (window, point) = underPointer(), let view = window.contentView?.hitTest(point) {
                view.scrollWheel(with: event)
            }
        }
        PadStops.follow()
        let dpad = pad.dpad
        let direction: PadStopMath.Direction? = dpad.up.isPressed ? .up : dpad.down.isPressed ? .down
            : dpad.left.isPressed ? .left : dpad.right.isPressed ? .right : nil
        if let direction, !dpadHeld, armed, !testing {
            PadStops.move(direction)
            post(.mouseMoved)
        }
        dpadHeld = direction != nil
        if back != backHeld, armed {
            backHeld = back
            if back { if self.back?() != true { escape() } }
        }
    }

    private func underPointer() -> (NSWindow, NSPoint)? {
        let mouse = NSEvent.mouseLocation
        let number = NSWindow.windowNumber(at: mouse, belowWindowWithWindowNumber: 0)
        guard let window = NSApp.window(withWindowNumber: number) else { return nil }
        return (window, window.convertPoint(fromScreen: mouse))
    }

    private func post(_ type: NSEvent.EventType) {
        guard let (window, point) = underPointer(),
              let event = NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: type == .mouseMoved ? 0 : 1,
                pressure: type == .leftMouseDown || type == .leftMouseDragged ? 1 : 0)
        else { return }
        NSApp.postEvent(event, atStart: false)
    }

    private func escape() {
        guard let window = NSApp.keyWindow else { return }
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            if let event = NSEvent.keyEvent(
                with: type, location: .zero, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, characters: "\u{1B}", charactersIgnoringModifiers: "\u{1B}",
                isARepeat: false, keyCode: 53) {
                NSApp.postEvent(event, atStart: false)
            }
        }
    }
}
#endif
