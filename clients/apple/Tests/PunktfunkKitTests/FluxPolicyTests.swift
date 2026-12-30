import XCTest
@testable import PunktfunkKit
@testable import PunktfunkShared

final class FluxPolicyTests: XCTestCase {
    func testNetworkScopeAndCompetitiveIsolation() {
        var saved = EffectiveSettings()
        saved.bitrateKbps = 48000
        saved.upscaleQuality = .performance
        saved.upscaleFactor = 2
        saved.hdrEnabled = true
        var live = saved
        NetworkPolicy.remote.apply(to: &live, tailnet: false)
        XCTAssertEqual(live, saved)
        NetworkPolicy.remote.apply(to: &live, tailnet: true)
        XCTAssertEqual(live.bitrateKbps, 0)
        live.prioritizeInput()
        XCTAssertEqual(live.upscaleQuality, .off)
        XCTAssertFalse(live.hdrEnabled)
        XCTAssertTrue(live.competitive)
        XCTAssertTrue(live.allowVRR)
        XCTAssertEqual(saved.bitrateKbps, 48000)
        XCTAssertEqual(saved.upscaleQuality, .performance)
    }

    #if os(macOS)
    func testEverySessionStartReadsTheSameSavedPolicy() throws {
        let name = "fluxarc.policy.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        func started(_ policy: NetworkPolicy?, _ address: String, game: Bool? = nil) -> EffectiveSettings {
            defaults.set(policy?.rawValue, forKey: "clone.networkPolicy")
            var settings = EffectiveSettings()
            (settings.bitrateKbps, settings.hdrEnabled) = (80_000, true)
            SessionPolicy.apply(to: &settings, address: address, defaults: defaults) { _ in game }
            return settings
        }
        XCTAssertEqual(started(nil, "100.100.1.2").bitrateKbps, 80_000)
        XCTAssertEqual(started(.inherited, "192.168.1.20").bitrateKbps, 80_000)
        XCTAssertEqual(started(.adaptive, "192.168.1.20").bitrateKbps, 0)
        XCTAssertEqual(started(.remote, "192.168.1.20").bitrateKbps, 80_000)
        XCTAssertEqual(started(.remote, "pc.tail1234.ts.net").bitrateKbps, 0)
        XCTAssertEqual(started(.remote, "fd-host.example.org").bitrateKbps, 80_000)
        defaults.set(true, forKey: "clone.competitive")
        let fast = started(.inherited, "192.168.1.20")
        XCTAssertEqual([fast.bitrateKbps, fast.smoothBuffer], [0, 0])
        XCTAssertFalse(fast.hdrEnabled || fast.vsync)
        XCTAssertEqual(fast.presentPriority, "latency")
        XCTAssertEqual(started(.inherited, "192.168.1.20", game: false).bitrateKbps, 80_000)
    }
    #endif

    func testBudgetRecoversWithoutChangingStreamSize() {
        XCTAssertEqual(UpscaleQuality(rawValue: "smart"), .performance)
        XCTAssertEqual(UpscaleQuality(rawValue: "vsr"), .performance)
    }

    func testLatencyMatchesTimestampsAndDoesNotInventMissingNetwork() {
        let meter = StageMetrics()
        meter.received(100_000_000, at: 112_000_000)
        meter.host(100_000_000, microseconds: 5000)
        meter.decoded(start: 110_000_000, end: 112_000_000)
        meter.displayed(start: 112_000_000, end: 119_000_000)
        let window = meter.drain(offset: 1_000_000)
        XCTAssertEqual(window.network, 8)
        XCTAssertEqual(window.decode, 2)
        XCTAssertEqual(window.display, 7)
        meter.received(200_000_000, at: 216_000_000)
        let second = meter.drain(offset: 0)
        XCTAssertNil(second.network)
        XCTAssertEqual(second.combined, 16)
    }
}
