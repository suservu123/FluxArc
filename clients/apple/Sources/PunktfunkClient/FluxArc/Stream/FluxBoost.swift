#if os(macOS)
import Foundation
import PunktfunkKit

// MARK: - FluxBoost
// Pauses background work of the app while streaming. Links: StageMetrics.swift, PeerTraffic.swift,
// StabilityGuard.swift, HostDiscovery.swift.
@MainActor
final class FluxBoost {
    private static var count = 0
    private static var bridges = 0
    static var active: Bool { count > 0 }
    static var watchingRoute: Bool { bridges > 0 }
    private let bridge: Bool
    private var running = true
    private var guardState = StabilityGuard()
    private var activity: NSObjectProtocol?
    private var sampler: Task<Void, Never>?
    private var peerBusy = false
    private var holdUntil: TimeInterval = 0
    private(set) var summary = "Boost active"
    private(set) var warning: String?

    init(bridge: Bool) {
        self.bridge = bridge
        Self.count += 1
        if bridge { Self.bridges += 1 }
        HostDiscovery.setQuiet(true)
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical],
            reason: "FluxArc Boost – interactive stream")
        sampler = Task { [weak self] in
            var previous: UInt64?
            while !Task.isCancelled {
                let bytes = await Task.detached(priority: .utility) { PeerTraffic.awdlBytes() }.value
                guard !Task.isCancelled, self != nil else { return }
                if let bytes, let previous { self?.peerBusy = bytes > previous }
                else { self?.peerBusy = false }
                previous = bytes
                do { try await Task.sleep(for: .seconds(3)) } catch { return }
            }
        }
    }

    func stop() {
        guard running else { return }
        running = false
        sampler?.cancel()
        sampler = nil
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        if bridge { Self.bridges -= 1 }
        Self.count -= 1
        if !Self.active {
            HostDiscovery.setQuiet(false)
        }
    }

    isolated deinit { stop() }

    func sample(_ connection: PunktfunkConnection, window: StageMetrics.Window?, queue: Double?, now: Double) {
        guard running else { return }
        let thermal = ProcessInfo.processInfo.thermalState
        let hot = thermal == .serious || thermal == .critical
        let total = (window?.admittedFrames ?? 0) + (window?.lostFrames ?? 0)
        let loss = 100 * Double(window?.lostFrames ?? 0) / Double(max(total, 1))
        let unstable = guardState.observe(jitter: window?.jitterMs, lossPercent: loss, queue: queue)
        if unstable && connection.wantsDecodeLatency() {
            connection.holdBitrateGrowth()
            holdUntil = now + 2
        }
        var notes = ["Boost"]
        warning = unstable ? "Unstable delivery" : nil
        if now < holdUntil { notes.append("Auto bitrate rise paused") } else if let warning { notes.append(warning) }
        if hot { notes.append(thermal == .critical ? "Heat critical" : "Heat serious") }
        else { notes.append(thermal == .fair ? "Warm" : "Thermal normal") }
        if peerBusy { notes.append("AWDL activity") }
        summary = notes.joined(separator: " · ")
    }
}
// End: FluxBoost
#endif
