import Foundation
import PunktfunkCore

// MARK: - MoonlightInput
// Sends keyboard, mouse, touch and pad input to a Moonlight host.
struct MoonlightInput {
    enum Call: Equatable {
        case key(code: UInt16, down: Bool, modifiers: UInt8)
        case mouseMove(dx: Int16, dy: Int16)
        case mousePosition(x: Int16, y: Int16, width: Int16, height: Int16)
        case mouseButton(Int32, down: Bool)
        case scroll(Int16, horizontal: Bool)
        case text(String)
        case padArrival(pad: UInt8, mask: UInt16, kind: UInt8)
        case pad(Pad, number: UInt8, mask: UInt16)
    }
    struct Pad: Equatable {
        var buttons: UInt32 = 0
        var lt: UInt8 = 0, rt: UInt8 = 0
        var lx: Int16 = 0, ly: Int16 = 0, rx: Int16 = 0, ry: Int16 = 0
    }

    private var pads: [UInt8: Pad] = [:]
    private var held: Set<UInt32> = []
    private var scrollRest = [0.0, 0.0]

    private var mask: UInt16 { pads.keys.reduce(0) { $0 | (1 << UInt16($1 & 15)) } }

    static func padKind(_ pref: UInt32) -> UInt8 {
        switch pref {
        case 2, 4, 7: 2
        case 8, 16, 17, 18: 3
        case 1, 3, 11: 1
        default: 0
        }
    }

    private var modifiers: UInt8 {
        var m: UInt8 = 0
        if held.contains(where: { [0x10, 0xA0, 0xA1].contains($0) }) { m |= 0x01 }
        if held.contains(where: { [0x11, 0xA2, 0xA3].contains($0) }) { m |= 0x02 }
        if held.contains(where: { [0x12, 0xA4, 0xA5].contains($0) }) { m |= 0x04 }
        if held.contains(where: { [0x5B, 0x5C].contains($0) }) { m |= 0x08 }
        return m
    }

    mutating func calls(for e: PunktfunkInputEvent) -> [Call] {
        let pad = UInt8(e.flags & 0xFF)
        switch UInt32(e.kind) {
        case PUNKTFUNK_INPUT_KIND_KEY_DOWN.rawValue, PUNKTFUNK_INPUT_KIND_KEY_UP.rawValue:
            let down = UInt32(e.kind) == PUNKTFUNK_INPUT_KIND_KEY_DOWN.rawValue
            if down { held.insert(e.code) } else { held.remove(e.code) }
            return [.key(code: 0x8000 | UInt16(truncatingIfNeeded: e.code), down: down, modifiers: modifiers)]
        case PUNKTFUNK_INPUT_KIND_MOUSE_MOVE.rawValue:
            return [.mouseMove(dx: Int16(clamping: e.x), dy: Int16(clamping: e.y))]
        case PUNKTFUNK_INPUT_KIND_MOUSE_MOVE_ABS.rawValue:
            return [.mousePosition(
                x: Int16(clamping: e.x), y: Int16(clamping: e.y),
                width: Int16(clamping: e.flags >> 16), height: Int16(clamping: e.flags & 0xFFFF))]
        case PUNKTFUNK_INPUT_KIND_MOUSE_BUTTON_DOWN.rawValue, PUNKTFUNK_INPUT_KIND_MOUSE_BUTTON_UP.rawValue:
            return [.mouseButton(
                Int32(truncatingIfNeeded: e.code),
                down: UInt32(e.kind) == PUNKTFUNK_INPUT_KIND_MOUSE_BUTTON_DOWN.rawValue)]
        case PUNKTFUNK_INPUT_KIND_MOUSE_SCROLL.rawValue:
            return [.scroll(Int16(clamping: e.x), horizontal: e.code == 1)]
        case PUNKTFUNK_INPUT_KIND_SCROLL.rawValue:
            let source = e.flags & 0xFF
            let wheel = source <= PUNKTFUNK_SCROLL_SOURCE_WHEEL.rawValue
            let axis = e.code == 1 ? 1 : 0
            scrollRest[axis] += Double(e.x) / 256 * (wheel ? 1 : 2)
            let whole = scrollRest[axis].rounded(.towardZero)
            scrollRest[axis] -= whole
            return whole == 0 ? [] : [.scroll(Int16(clamping: Int(whole)), horizontal: axis == 1)]
        case PUNKTFUNK_INPUT_KIND_TEXT_INPUT.rawValue:
            return Unicode.Scalar(e.code).map { [.text(String($0))] } ?? []
        case PUNKTFUNK_INPUT_KIND_GAMEPAD_ARRIVAL.rawValue:
            pads[pad] = Pad()
            return [.padArrival(pad: pad, mask: mask, kind: Self.padKind(e.code))]
        case PUNKTFUNK_INPUT_KIND_GAMEPAD_REMOVE.rawValue:
            guard pads.removeValue(forKey: pad) != nil else { return [] }
            return [.pad(Pad(), number: pad, mask: mask)]
        case PUNKTFUNK_INPUT_KIND_GAMEPAD_BUTTON.rawValue:
            var state = pads[pad] ?? Pad()
            if e.x != 0 { state.buttons |= e.code } else { state.buttons &= ~e.code }
            pads[pad] = state
            return [.pad(state, number: pad, mask: mask)]
        case PUNKTFUNK_INPUT_KIND_GAMEPAD_AXIS.rawValue:
            var state = pads[pad] ?? Pad()
            switch e.code {
            case 0: state.lx = Int16(clamping: e.x)
            case 1: state.ly = Int16(clamping: e.x)
            case 2: state.rx = Int16(clamping: e.x)
            case 3: state.ry = Int16(clamping: e.x)
            case 4: state.lt = UInt8(clamping: e.x)
            default: state.rt = UInt8(clamping: e.x)
            }
            pads[pad] = state
            return [.pad(state, number: pad, mask: mask)]
        default:
            return []
        }
    }
}
// End: MoonlightInput
