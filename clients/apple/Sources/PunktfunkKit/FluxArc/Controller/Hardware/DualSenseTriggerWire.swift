import Foundation

// MARK: - DualSenseTriggerEffect
// Adaptive trigger effects in the DualSense byte format. Links: DualSenseTriggerEffect.swift.
extension DualSenseTriggerEffect {
    var wireBlock: [UInt8] {
        var block = [UInt8](repeating: 0, count: 11)
        func zone(_ position: Float) -> Int { max(0, min(9, Int((position * 9).rounded()))) }
        func level(_ strength: Float) -> UInt32 { UInt32(max(0, min(7, Int((strength * 8).rounded()) - 1))) }
        func zones(_ mode: UInt8, _ strengths: [Float]) {
            var mask: UInt16 = 0, packed: UInt32 = 0
            for (i, strength) in strengths.prefix(10).enumerated() where strength > 0 {
                mask |= 1 << i
                packed |= level(strength) << (3 * UInt32(i))
            }
            block[0] = mode
            block[1] = UInt8(truncatingIfNeeded: mask)
            block[2] = UInt8(truncatingIfNeeded: mask >> 8)
            for i in 0..<4 { block[3 + i] = UInt8(truncatingIfNeeded: packed >> (8 * UInt32(i))) }
        }
        func from(_ start: Float, _ value: Float) -> [Float] {
            (0..<10).map { $0 >= zone(start) ? value : 0 }
        }
        func span(_ mode: UInt8, _ start: Float, _ end: Float, _ force: UInt32) {
            let first = min(zone(start), 8), last = max(zone(end), first + 1)
            let mask: UInt16 = 1 << first | 1 << last
            block[0] = mode
            block[1] = UInt8(truncatingIfNeeded: mask)
            block[2] = UInt8(truncatingIfNeeded: mask >> 8)
            block[3] = UInt8(truncatingIfNeeded: force)
        }
        switch self {
        case .off:
            block[0] = 0x05
        case let .feedback(start, strength):
            zones(0x21, from(start, strength))
        case let .positionalFeedback(strengths):
            zones(0x21, strengths)
        case let .weapon(start, end, strength):
            span(0x25, start, end, level(strength))
        case let .slope(start, end, draw, snap):
            span(0x22, start, end, level(draw) | level(snap) << 3)
        case let .vibration(start, amplitude, frequency):
            zones(0x26, from(start, amplitude))
            block[9] = UInt8(max(0, min(255, frequency * 255)))
        case let .positionalVibration(amplitudes, frequency):
            zones(0x26, amplitudes)
            block[9] = UInt8(max(0, min(255, frequency * 255)))
        }
        return block
    }
}
// End: DualSenseTriggerEffect

#if os(macOS)
import IOKit.hid

// MARK: - DualSenseHID
// DualSense HID report ids and layout. Links: DualSenseHID.swift, DualSenseTriggerEffect.swift,
// ClientLog.swift.
extension DualSenseHID {
    static func sendTrigger(_ effect: DualSenseTriggerEffect, right: Bool, at location: UInt32?) {
        sendTrigger(block: effect.wireBlock, right: right, at: location)
    }

    static let autoTriggerBlock: [UInt8] = [0x06, 10, 255, 40, 0, 0, 0, 0, 0, 0, 0]

    static func sendTrigger(block: [UInt8], right: Bool, at location: UInt32?) {
        func fill(_ d: inout [UInt8], _ base: Int) {
            d[base] = right ? 0x04 : 0x08
            let at = base + (right ? 10 : 21)
            d.replaceSubrange(at..<at + 11, with: block)
        }
        var usb = [UInt8](repeating: 0, count: 48)
        usb[0] = 0x02
        fill(&usb, 1)
        let bluetooth = bluetoothFrame { fill(&$0, $1) }

        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let found = devices(in: manager, at: location)
        defer { IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone)) }
        for device in found {
            let transport = (IOHIDDeviceGetProperty(device, kIOHIDTransportKey as CFString) as? String)?
                .lowercased() ?? ""
            let report = transport.contains("bluetooth") ? bluetooth : fitted(usb, to: device)
            let result = IOHIDDeviceSetReport(
                device, kIOHIDReportTypeOutput, CFIndex(report[0]), report, report.count)
            ClientLog(category: "gamepad").info(
                "trigger effect 0x\(String(block[0], radix: 16)) over \(transport): \(result)")
        }
    }
}
// End: DualSenseHID
#endif
