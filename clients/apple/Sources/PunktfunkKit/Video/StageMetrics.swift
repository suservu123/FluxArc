import Foundation

/// Per-connection timing. No transport polls here. One consumer drains once a second.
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
        lock.withLock { shown += 1 }
        if start > 0 { display.record(ptsNs: UInt64(start), atNs: end, offsetNs: 0) }
    }


    public struct Window: Sendable {
        public let lostFrames, admittedFrames: Int
        /// Network transit spread, in ms, for frames with matched host timings.
        public let jitterMs: Double?
        public let ticks, shown: Int
        public let panel: PanelInfo?
        public let network, combined, decode, display: Double?
    }

    public func drain(offset: Int64) -> Window {
        let (frames, host, count, presented, info, lost, admitted) = lock.withLock {
            let snapshot = (arrivals, times, ticks, shown, panel, missing, admittedCount)
            missing = 0
            admittedCount = 0
            ticks = 0
            shown = 0
            panel = nil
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
                      ticks: count, shown: presented, panel: info, network: middle, combined: median(combined),
                      decode: decode.drain()?.p50Ms, display: display.drain()?.p50Ms)
    }
}
