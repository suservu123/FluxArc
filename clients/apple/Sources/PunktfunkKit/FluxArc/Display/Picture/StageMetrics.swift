import Foundation

// MARK: - LowLatency
// Present pacing numbers: frame counts, screen rate and low latency mode. Links: PresentDiagnostics.swift,
// LatencyMeter.swift.
public enum LowLatency: String, Sendable { case on, off, paused }

public final class StageMetrics: @unchecked Sendable {
    private let lock = NSLock()
    private var arrivals: [UInt64: Int64] = [:]
    private var times: [UInt64: UInt32] = [:]
    private let decode = LatencyMeter()
    private let display = LatencyMeter()

    private var missing = 0
    private var admittedCount = 0
    func admitted(gap: UInt32) {
        lock.withLock {
            admittedCount += 1
            missing += Int(gap)
        }
    }

    private var ticks = 0
    private var shown = 0
    private var panel: PanelInfo?
    private var early = LowLatency.off

    private var glass: [Int64] = []

    public var lowLatency: LowLatency { lock.withLock { early } }

    func setLowLatency(_ state: LowLatency) { lock.withLock { early = state } }

    func linkTick(panel: PanelInfo) {
        lock.withLock {
            ticks += 1
            self.panel = panel
        }
    }

    public init() {}

    public func received(_ pts: UInt64, at stamp: Int64) {
        guard pts > 0 && stamp > 0 else { return }
        lock.withLock {
            if arrivals.count >= 1024 { arrivals.removeAll(keepingCapacity: true) }
            arrivals[pts] = stamp
        }
    }

    public func host(_ pts: UInt64, microseconds: UInt32) {
        lock.withLock {
            if times.count >= 1024 { times.removeAll(keepingCapacity: true) }
            times[pts] = microseconds
        }
    }

    func decoded(start: Int64, end: Int64) {
        if start > 0 { decode.record(ptsNs: UInt64(start), atNs: end, offsetNs: 0) }
    }

    func displayed(start: Int64, end: Int64) {
        lock.withLock {
            shown += 1
            if glass.count < 1024 { glass.append(end) }
        }
        if start > 0 { display.record(ptsNs: UInt64(start), atNs: end, offsetNs: 0) }
    }


    public struct Window: Sendable {
        public let lostFrames, admittedFrames: Int
        public let jitterMs: Double?
        public let ticks, shown: Int
        public let panel: PanelInfo?
        public let screenHz: Double?
        public let network, combined, decode, display: Double?
    }

    static func screenHz(_ glass: [Int64], panel: PanelInfo?) -> Double? {
        let times = glass.sorted()
        let gaps = zip(times.dropFirst(), times).map { $0 - $1 }.filter { $0 > 0 }.sorted()
        guard gaps.count >= 5, let panel, panel.maxHz > 0 else { return nil }
        return min(max(1e9 / Double(gaps[gaps.count / 2]), panel.minHz), panel.maxHz)
    }

    public func drain(offset: Int64) -> Window {
        let (frames, host, count, presented, info, lost, admitted, onGlass) = lock.withLock {
            let snapshot = (arrivals, times, ticks, shown, panel, missing, admittedCount, glass)
            missing = 0
            admittedCount = 0
            ticks = 0
            shown = 0
            panel = nil
            glass.removeAll(keepingCapacity: true)
            arrivals = [:]
            times = [:]
            return snapshot
        }
        var network = [Double](), combined = [Double]()
        for (pts, stamp) in frames {
            let duration = Double(stamp &+ offset &- Int64(bitPattern: pts)) / 1e6
            guard duration >= 0, duration < 2000 else { continue }
            combined.append(duration)
            if let us = host[pts] {
                let transit = duration - Double(us) / 1000
                if transit >= 0 { network.append(transit) }
            }
        }
        func median(_ a: [Double]) -> Double? { a.isEmpty ? nil : a.sorted()[a.count / 2] }
        network.sort()
        let middle = network.isEmpty ? nil : network[network.count / 2]
        let spread = network.count >= 20 ? network[(network.count * 95 - 1) / 100] - network[network.count / 2] : nil
        return Window(lostFrames: lost, admittedFrames: admitted, jitterMs: spread,
                      ticks: count, shown: presented, panel: info, screenHz: Self.screenHz(onGlass, panel: info),
                      network: middle, combined: median(combined),
                      decode: decode.drain()?.p50Ms, display: display.drain()?.p50Ms)
    }
}
// End: LowLatency
