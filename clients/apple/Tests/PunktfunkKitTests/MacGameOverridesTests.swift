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
