import Foundation
import PunktfunkShared
import XCTest

final class MacGameOverridesTests: XCTestCase {
    private func isolatedDefaults() -> UserDefaults {
        let suite = "MacGameOverridesTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        return defaults
    }

    func testScopedPartialOverrideAndReset() {
        let defaults = isolatedDefaults()
        let host = UUID()
        let game = "store/a.遊戲"
        var local = MacGameOverrides()
        local.bitrateKbps = 35_000
        local.save(hostID: host, gameID: game, defaults: defaults)

        var base = EffectiveSettings()
        base.bitrateKbps = 10_000
        base.matchWindow = true
        base.presetName = "Travel"
        var effective = base
        for other in [nil, "", DeepLink.desktopID, "store/b"] {
            MacGameOverrides.apply(to: &effective, hostID: host, gameID: other, defaults: defaults)
        }
        MacGameOverrides.apply(to: &effective, hostID: UUID(), gameID: game, defaults: defaults)
        XCTAssertEqual(effective, base)

        MacGameOverrides.apply(to: &effective, hostID: host, gameID: game, defaults: defaults)
        var expected = base
        expected.bitrateKbps = 35_000
        XCTAssertEqual(effective, expected)

        MacGameOverrides().save(hostID: host, gameID: game, defaults: defaults)
        XCTAssertEqual(MacGameOverrides.load(hostID: host, gameID: game, defaults: defaults),
                       MacGameOverrides())
    }

    func testExplicitAutomaticAndOffSurviveStorage() {
        let defaults = isolatedDefaults()
        let host = UUID()
        var local = MacGameOverrides()
        local.resolution = .init(width: 0, height: 0)
        local.gamepadType = 0
        local.hdrEnabled = false
        local.bitrateKbps = 0
        local.save(hostID: host, gameID: "a", defaults: defaults)

        var effective = EffectiveSettings()
        effective.width = 1280
        effective.height = 720
        effective.matchWindow = true
        effective.renderScale = 1.5
        effective.upscaleFactor = 2
        effective.refreshHz = 60
        effective.gamepadType = 2
        effective.hdrEnabled = true
        effective.bitrateKbps = 45_000
        let applied = MacGameOverrides.apply(
            to: &effective, hostID: host, gameID: "a", defaults: defaults)
        XCTAssertEqual(applied, local)
        XCTAssertFalse(effective.matchWindow)
        XCTAssertEqual(effective.gamepadType, 0)
        XCTAssertFalse(effective.hdrEnabled)
        XCTAssertEqual(effective.bitrateKbps, 0)
        let mode = effective.streamMode(native: (1920, 1080, 120))
        XCTAssertEqual(mode.width, 1920)
        XCTAssertEqual(mode.height, 1080)
        XCTAssertEqual(mode.hz, 60)
    }
}
#if os(macOS)
final class MacGameStreamOverridesTests: XCTestCase {
    func testTheStreamChoicesApplyAndTheOutputSizeStaysTheOutput() {
        let defaults = UserDefaults(suiteName: "MacGameStreamOverridesTests")!
        defaults.removePersistentDomain(forName: "MacGameStreamOverridesTests")
        let host = UUID()
        var game = MacGameOverrides()
        game.resolution = .init(width: 3456, height: 2234)
        game.refreshHz = 60
        game.codec = "hevc"
        game.upscale = UpscaleQuality.quality.rawValue
        game.audioChannels = 6
        game.enable444 = false
        game.save(hostID: host, gameID: "g", defaults: defaults)

        var effective = EffectiveSettings()
        effective.enable444 = true
        MacGameOverrides.apply(to: &effective, hostID: host, gameID: "g", defaults: defaults)
        XCTAssertEqual(effective.refreshHz, 60)
        XCTAssertEqual(effective.codec, "hevc")
        XCTAssertEqual(effective.upscaleQuality, .quality)
        XCTAssertEqual(effective.upscaleFactor, 1.5)
        XCTAssertEqual(effective.width, 3456)
        XCTAssertEqual(effective.audioChannels, 6)
        XCTAssertFalse(effective.enable444)
    }

    func testResumeTakesOnlyTheLiveChoices() {
        let name = "MacGameLiveTests"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let host = UUID()
        var game = MacGameOverrides()
        game.upscaler = Upscaler.anime4K.rawValue
        game.sharpness = 0.5
        game.save(hostID: host, gameID: "g", defaults: defaults)
        var session = EffectiveSettings()
        session.allowVRR = true
        session.inheritedLive = session.live
        MacGameOverrides.apply(to: &session, hostID: host, gameID: "g", defaults: defaults)
        XCTAssertEqual(session.upscaler, .anime4K)

        let started = session
        game.upscaler = nil
        game.sharpness = nil
        game.allowVRR = false
        game.refreshHz = 60
        game.codec = "hevc"
        game.applyLive(to: &session)
        XCTAssertEqual(session.upscaler, .metalFX)
        XCTAssertEqual(session.sharpness, 0)
        XCTAssertFalse(session.allowVRR)
        session.live = started.live
        XCTAssertEqual(session, started)
    }

    func testAnOldSavedChoiceStillLoads() throws {
        let old = Data(#"{"bitrateKbps":5000}"#.utf8)
        let value = try JSONDecoder().decode(MacGameOverrides.self, from: old)
        XCTAssertEqual(value.bitrateKbps, 5000)
        XCTAssertNil(value.codec)
        XCTAssertNil(value.upscale)
    }
}
#endif
#if os(macOS)
final class DisplayProfileTests: XCTestCase {
    func testADisplaysChoicesSitUnderTheResolvedSettings() {
        let name = "DisplayProfileTests"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        var screen = MacGameOverrides()
        screen.refreshHz = 165
        screen.upscale = UpscaleQuality.balanced.rawValue
        screen.save(display: "A", defaults: defaults)

        let on = EffectiveSettings.resolve(host: nil, selection: .defaults, display: "A", defaults: defaults)
        XCTAssertEqual(on.refreshHz, 165)
        XCTAssertEqual(on.upscaleFactor, 1.7)
        let other = EffectiveSettings.resolve(host: nil, selection: .defaults, display: "B", defaults: defaults)
        XCTAssertNotEqual(other.refreshHz, 165)
        MacGameOverrides().save(display: "A", defaults: defaults)
        XCTAssertEqual(MacGameOverrides.load(display: "A", defaults: defaults), MacGameOverrides())
    }
}
#endif
