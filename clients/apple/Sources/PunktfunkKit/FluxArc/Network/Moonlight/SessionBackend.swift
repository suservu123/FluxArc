import Foundation
import PunktfunkCore

// MARK: - MoonlightRateState
// What a session shows about its bitrate.
public struct MoonlightRateState: Equatable, Sendable {
    public enum Mode: Sendable { case automatic, fixed, interrupted }
    public let kbps: Int
    public let mode: Mode
}
// End: MoonlightRateState

// MARK: - SessionBackend
// Interface shared by Punktfunk and Moonlight sessions. Links: PunktfunkConnection.swift.
protocol SessionBackend: AnyObject {
    var codecByte: UInt8 { get }
    var isEnded: Bool { get }
    var endReason: PunktfunkConnection.SessionEndReason { get }
    func nextVideo(timeoutMs: UInt32) -> AccessUnit?
    func nextAudio(timeoutMs: UInt32) -> (samples: [Float], frames: Int)?
    func nextRumble(timeoutMs: UInt32) -> (pad: UInt16, low: UInt16, high: UInt16, leftTrigger: UInt16, rightTrigger: UInt16)?
    func nextHidOutput(timeoutMs: UInt32) -> PunktfunkConnection.HidOutputEvent?
    func send(_ event: PunktfunkInputEvent)
    func sendTouchpad(pad: UInt8, finger: UInt8, active: Bool, x: UInt16, y: UInt16)
    func sendMotion(pad: UInt8, gyro: (Int16, Int16, Int16), accel: (Int16, Int16, Int16))
    func requestKeyframe()
    var rate: MoonlightRateState { get }
    var wantsDecodeLatency: Bool { get }
    func reportDecode(us: UInt32)
    func holdBitrateGrowth()
    func hudLines() -> [PunktfunkConnection.HudLine]
    func close()
}
// End: SessionBackend

// MARK: - HandOff
// Passes a result from a callback to the waiting caller.
final class HandOff<Element>: @unchecked Sendable {
    private let lock = NSCondition()
    private var items: [Element] = []
    private var closed = false
    private let capacity: Int

    init(capacity: Int) { self.capacity = capacity }

    @discardableResult
    func push(_ item: Element) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let overflow = items.count >= capacity
        if overflow { items.removeAll(keepingCapacity: true) }
        items.append(item)
        lock.signal()
        return !overflow
    }

    func pop(timeoutMs: UInt32) -> Element? {
        lock.lock()
        defer { lock.unlock() }
        if items.isEmpty, !closed, timeoutMs > 0 {
            let until = Date(timeIntervalSinceNow: Double(timeoutMs) / 1000)
            while items.isEmpty, !closed, lock.wait(until: until) {}
        }
        return items.isEmpty ? nil : items.removeFirst()
    }

    func close() {
        lock.lock()
        closed = true
        items.removeAll()
        lock.broadcast()
        lock.unlock()
    }
}
// End: HandOff
