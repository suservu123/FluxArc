import Foundation

// MARK: - InputDelay
// Estimates input latency for the overlay.
public struct InputDelay: Sendable {
    public enum Device: Sendable { case controller, mouse, keyboard }
    public enum Source: String, Sendable, CaseIterable { case controller = "Controller", desk = "Mouse + keyboard" }

    public struct Reading: Equatable, Sendable {
        public let source: Source
        public let reportMs: Double
        public let macMs: Double
    }

    private struct Samples {
        var last = 0.0
        var heard = 0
        var reportMs = 0.0
        var gaps: [Double] = []
        var inMac: [Double] = []
    }

    private var samples: [Device: Samples] = [:]
    private var current: Source?

    mutating func note(_ device: Device, event: Double, sent: Double) {
        var s = samples[device] ?? Samples()
        guard event != s.last, Self.fits(event, sent) else {
            if device == .controller, event == 0 || event != s.last {
                s.heard += 1
                samples[device] = s
            }
            return
        }
        s.heard += 1
        if s.inMac.count >= 4096 { (s.gaps, s.inMac) = ([], []) }
        if device != .keyboard, event > s.last, event - s.last < 0.02 { s.gaps.append(event - s.last) }
        s.inMac.append(sent - event)
        s.last = event
        samples[device] = s
    }

    static func fits(_ event: Double, _ now: Double) -> Bool { now >= event && now - event < 0.1 }

    static func aligned(_ event: Double, now: Double, clocks: [Double]) -> Double {
        guard !fits(event, now), let clock = clocks.first(where: { fits(event, $0) }) else { return event }
        return now - (clock - event)
    }

    mutating func drain() -> Reading? {
        defer {
            for device in samples.keys {
                samples[device]?.gaps = []
                samples[device]?.inMac = []
                samples[device]?.heard = 0
            }
        }
        let pad = samples[.controller]?.inMac ?? []
        let padHeard = (samples[.controller]?.heard ?? 0) > 0
        let desk = (samples[.mouse]?.inMac ?? []) + (samples[.keyboard]?.inMac ?? [])
        let source: Source
        switch (!padHeard, desk.isEmpty) {
        case (true, true): return nil
        case (false, true): source = .controller
        case (true, false): source = .desk
        case (false, false): source = current ?? .controller
        }
        current = source
        func median(_ values: [Double]) -> Double { values.isEmpty ? 0 : 1000 * values.sorted()[values.count / 2] }
        let device = source == .controller ? Device.controller : .mouse
        if let gaps = samples[device]?.gaps, !gaps.isEmpty { samples[device]?.reportMs = median(gaps) }
        return Reading(source: source, reportMs: samples[device]?.reportMs ?? 0,
                       macMs: median(source == .controller ? pad : desk))
    }
}
// End: InputDelay
