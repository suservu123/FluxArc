#if os(macOS)
import CMoonlight
import Foundation
import PunktfunkCore

// MARK: - MoonlightRatePlan
// Opening bitrate for a Moonlight session. Links: HostRoute.swift.
struct MoonlightRatePlan: Equatable {
    let startKbps: Int
    let capKbps: Int

    init(width: Int, height: Int, fps: Int, hevc: Bool, linkMbps: Int, wired: Bool, remote: Bool) {
        let needed = Double(width * height * fps) * (hevc ? 0.16 : 0.21) / 1000
        let share = linkMbps > 0 ? Double(linkMbps) * 1000 * (wired ? 0.7 : 0.5) : 500_000
        capKbps = max(5_000, Int(min(share, 500_000)))
        startKbps = max(5_000, min(capKbps, Int(remote ? min(needed, 20_000) : needed)))
    }

    static func toward(_ address: String, width: Int, height: Int, fps: Int, hevc: Bool) -> MoonlightRatePlan {
        var kind: UInt8 = 0, mbps: UInt32 = 0
        // Link: calls Rust in crates/client/punktfunk-ffi/src/connection/connect.rs.
        _ = address.withCString { punktfunk_local_link_facts($0, &kind, &mbps) }
        return MoonlightRatePlan(
            width: width, height: height, fps: fps, hevc: hevc, linkMbps: Int(mbps),
            wired: kind == UInt8(PUNKTFUNK_IFACE_KIND_ETHERNET), remote: HostRoute.of(address) != .lan)
    }
}
// End: MoonlightRatePlan

// MARK: - MoonlightRate
// Automatic bitrate over /bitrate, driven by the Rust core (punktfunk-ffi/src/rate.rs). Links:
// MoonlightHost.swift, SessionBackend.swift.
final class MoonlightRate: @unchecked Sendable {
    enum Answer: Equatable { case granted(Int), unsupported, unanswered }
    typealias Ask = @Sendable (Int) -> Answer

    private let queue = DispatchQueue(label: "fluxarc.moonlight.rate", qos: .utility)
    private let lock = NSLock()
    private let plan: MoonlightRatePlan
    private let mode: (width: Int, height: Int, fps: Int, hevc: Bool)
    private let ask: Ask
    private let read: @Sendable () -> RTP_VIDEO_STATS?
    private var driver: OpaquePointer?
    private var timer: DispatchSourceTimer?
    private var totals = PunktfunkRateTotals()
    private var last = RTP_VIDEO_STATS()
    private var refusals = 0, silences = 0
    private var askAgain = DispatchTime.now()
    private var decode: (sum: UInt64, count: UInt32) = (0, 0)
    private var kbps: Int
    private var stopped = false

    init(
        plan: MoonlightRatePlan, mode: (width: Int, height: Int, fps: Int, hevc: Bool),
        read: @escaping @Sendable () -> RTP_VIDEO_STATS?, ask: @escaping Ask
    ) {
        (self.plan, self.mode, self.read, self.ask, kbps) = (plan, mode, read, ask, plan.startKbps)
    }

    // Link: calls Rust in crates/client/punktfunk-ffi/src/rate.rs.
    deinit { if let driver { punktfunk_rate_free(driver) } }

    var now: MoonlightRateState {
        lock.withLock {
            MoonlightRateState(
                kbps: kbps, mode: silences > 0 ? .interrupted : driver == nil ? .fixed : .automatic)
        }
    }

    func start() {
        queue.async { [weak self] in self?.offer() }
    }

    func stop() {
        lock.withLock { stopped = true }
        queue.async { [self] in
            timer?.cancel()
            timer = nil
        }
    }

    func frame(ptsUs: UInt64, firstUs: UInt64, wholeUs: UInt64, hostTenthsMs: UInt16) {
        let base = Int64(ptsUs) + Int64(hostTenthsMs) * 100
        lock.withLock {
            punktfunk_rate_frame(
                driver, ptsUs * 1000, (Int64(firstUs) - base) * 1000, (Int64(wholeUs) - base) * 1000)
        }
    }

    func lost(_ frames: Int) { lock.withLock { totals.frames_dropped += UInt64(frames) } }
    func backlog() { lock.withLock { punktfunk_rate_backlog(driver) } }
    func hold() { lock.withLock { punktfunk_rate_hold(driver) } }
    func decoded(us: UInt32) {
        lock.withLock { decode = (decode.sum + UInt64(us), decode.count + 1) }
    }

    private func offer() {
        guard !lock.withLock({ stopped }) else { return }
        guard case let .granted(granted) = hear(ask(plan.startKbps)) else {
            guard lock.withLock({ refusals < 3 }) else { return }
            queue.asyncAfter(deadline: lock.withLock { askAgain }) { [weak self] in self?.offer() }
            return
        }
        lock.withLock {
            kbps = granted
            decode = (0, 0)
            driver = punktfunk_rate_new(
                UInt32(granted), UInt32(plan.capKbps), UInt32(mode.width), UInt32(mode.height),
                UInt32(mode.fps), mode.hevc)
        }
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 0.1, repeating: 0.1)
        timer.setEventHandler { [weak self] in self?.step() }
        timer.resume()
        self.timer = timer
    }

    private func step() {
        guard !lock.withLock({ stopped }), let stats = read() else { return }
        let wanted: UInt32 = lock.withLock {
            totals.add(stats, since: last)
            last = stats
            if decode.count > 0 { punktfunk_rate_decode(driver, decode.sum, decode.count) }
            decode = (0, 0)
            return punktfunk_rate_tick(driver, &totals)
        }
        guard wanted > 0 else { return }
        let answer = lock.withLock({ askAgain }) > .now() ? nil : hear(ask(Int(wanted)))
        lock.withLock {
            var granted = 0
            if case let .granted(rate) = answer { (kbps, granted) = (rate, rate) }
            punktfunk_rate_answer(driver, wanted, UInt32(granted))
            guard refusals >= 3 else { return }
            timer?.cancel()
            timer = nil
            punktfunk_rate_free(driver)
            driver = nil
        }
    }

    private func hear(_ answer: Answer) -> Answer {
        lock.withLock {
            switch answer {
            case .granted: (refusals, silences) = (0, 0)
            case .unsupported: (refusals, silences) = (refusals + 1, 0)
            case .unanswered: silences += 1
            }
            askAgain = .now() + Self.wait(refusals: refusals, silences: silences)
        }
        return answer
    }

    static func wait(refusals: Int, silences: Int) -> Double {
        if silences > 0 { return min(8, pow(2, Double(silences - 1))) }
        return refusals > 0 ? 1 : 0
    }
}

extension PunktfunkRateTotals {
    mutating func add(_ now: RTP_VIDEO_STATS, since last: RTP_VIDEO_STATS) {
        packets_received += UInt64(now.packetCountVideo &- last.packetCountVideo)
            + UInt64(now.packetCountFec &- last.packetCountFec)
        bytes_received += UInt64(now.byteCountReceived &- last.byteCountReceived)
        packets_recovered += UInt64(now.packetCountFecRecovered &- last.packetCountFecRecovered)
        packets_lost += UInt64(now.packetCountFecFailed &- last.packetCountFecFailed)
    }
}

extension MoonlightHost {
    func setBitrate(_ kbps: Int) -> MoonlightRate.Answer {
        let encoder = kbps * 4 / 5
        do {
            let reply = try get(
                "bitrate", [("bitrate", "\(encoder)"), ("clientname", "FluxArc")], https: true, wait: 3)
            let applied = Self.values(reply, "bitrate").first.flatMap { Int($0) } ?? encoder
            return applied > 0 ? .granted(applied * 5 / 4) : .unsupported
        } catch let error as MoonlightError where error.kind == .unreachable {
            return .unanswered
        } catch {
            return .unsupported
        }
    }
}
// End: MoonlightRate
#endif
