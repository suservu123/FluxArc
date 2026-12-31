import Foundation

// MARK: - PadRawState
// Raw state of a controller read over HID.
public struct PadRawState: Equatable, Sendable {
    public var leftStop = 0, rightStop = 0
    public var mute = false, leftFn = false, rightFn = false

    public init() {}

    public static func micPacket(report: [UInt8]) -> [UInt8]? {
        guard report.count >= 74, report[0] == 0x31, report[1] & 0x02 != 0 else { return nil }
        return Array(report[3..<74])
    }

    public init?(report: [UInt8]) {
        guard Self.micPacket(report: report) == nil else { return nil }
        let base: Int
        switch report.first {
        case 0x01 where report.count >= 64: base = 1
        case 0x31 where report.count >= 64: base = 2
        default: return nil
        }
        let stops = report[base + 49]
        leftStop = Int(stops >> 4 & 3)
        rightStop = Int(stops >> 6)
        let buttons = report[base + 9]
        mute = buttons & 0x04 != 0
        leftFn = buttons & 0x10 != 0
        rightFn = buttons & 0x20 != 0
    }
}
// End: PadRawState

#if os(macOS)
import GameController
import IOKit.hid

// MARK: - PadRawReader
// Reads HID reports for buttons GameController does not expose. Links: DualSenseHID.swift.
@MainActor
public final class PadRawReader: ObservableObject {
    @Published public private(set) var state = PadRawState()
    @Published public private(set) var isEdge = false
    @Published public private(set) var firmware: String?
    public var onMute: (() -> Void)?
    private var manager: IOHIDManager?
    private var light: DualSenseHID?
    private let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 128)

    public init() {}

    deinit { buffer.deallocate() }

    public func start(for controller: GCController?) {
        stop()
        state = PadRawState()
        firmware = nil
        isEdge = false
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        let location = controller.flatMap(DualSenseHID.locationID(for:))
        guard let device = DualSenseHID.devices(in: manager, at: location).first else { return }
        self.manager = manager
        firmware = Self.firmware(of: device)
        isEdge = IOHIDDeviceGetProperty(device, kIOHIDProductIDKey as CFString) as? Int == 0x0DF2
        let hid = DualSenseHID()
        if hid.open(preferringLocationID: location) {
            light = hid
            hid.micFilter()
            hid.bluetoothMicOff()
        }
        IOHIDDeviceRegisterInputReportCallback(
            device, buffer, 128,
            { context, _, _, _, _, report, length in
                guard let context else { return }
                let bytes = Array(UnsafeBufferPointer(start: report, count: length))
                let reader = Unmanaged<PadRawReader>.fromOpaque(context).takeUnretainedValue()
                MainActor.assumeIsolated { reader.take(bytes) }
            }, Unmanaged.passUnretained(self).toOpaque())
    }

    nonisolated static func firmware(report: [UInt8]) -> String? {
        guard report.count >= 32, report[0] == 0x20 else { return nil }
        let version = (0..<4).reduce(UInt32(0)) { $0 | UInt32(report[28 + $1]) << (8 * $1) }
        guard version != 0 else { return nil }
        let date = String(decoding: report[1..<12].filter { (32...126).contains($0) }, as: UTF8.self)
        return String(format: "0x%08x", version) + (date.isEmpty ? "" : " · " + date)
    }

    private static func firmware(of device: IOHIDDevice) -> String? {
        var report = [UInt8](repeating: 0, count: 64)
        var length = report.count
        guard IOHIDDeviceGetReport(device, kIOHIDReportTypeFeature, 0x20, &report, &length) == kIOReturnSuccess
        else { return nil }
        return firmware(report: Array(report.prefix(length)))
    }

    public func setMuteLight(_ on: Bool) { light?.micLED(mode: on ? 1 : 0) }

    public func stop() {
        light?.close()
        light = nil
        guard let manager else { return }
        for device in IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> ?? [] {
            IOHIDDeviceRegisterInputReportCallback(device, buffer, 128, nil, nil)
        }
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        self.manager = nil
    }

    private func take(_ report: [UInt8]) {
        guard var next = PadRawState(report: report) else { return }
        if !isEdge { (next.leftStop, next.rightStop, next.leftFn, next.rightFn) = (0, 0, false, false) }
        guard next != state else { return }
        let pressedMute = next.mute && !state.mute
        state = next
        if pressedMute { onMute?() }
    }
}
// End: PadRawReader
#endif
