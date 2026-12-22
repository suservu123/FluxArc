import XCTest
@testable import PunktfunkKit

final class PadProfilesTests: XCTestCase {
    func testRadialRescalingBeforeSensitivity() {
        let profile = PadProfile(name: "Aim", deadzone: 0.2, sensitivity: 0.5)
        XCTAssertEqual(profile.stick(0.1, -0.1).0, 0)
        XCTAssertEqual(profile.stick(0, 0.2).1, 0)
        XCTAssertEqual(profile.stick(-0.6, 0).0, -0.25, accuracy: 0.00001)
        let fast = PadProfile(name: "Fast", sensitivity: 2)
        let (x, y) = fast.stick(0.6, -0.8)
        XCTAssertEqual(x, 0.6, accuracy: 0.00001)
        XCTAssertEqual(y, -0.8, accuracy: 0.00001)
        XCTAssertEqual(fast.stick(0, 0.25).1, 0.5)
    }

    func testSwapsKeepIndependentReleasesAndProtectSystemButtons() {
        var profile = PadProfile(name: "Southpaw")
        let a = GamepadWire.a, b = GamepadWire.b, x = GamepadWire.x
        profile.assign(a, to: b)
        profile.assign(x, to: b)
        profile.assign(a, to: GamepadWire.guide)
        profile.assign(GamepadWire.misc1, to: a)
        XCTAssertEqual(profile.output(for: a), x)
        XCTAssertEqual(profile.output(for: x), b)
        XCTAssertEqual(profile.output(for: b), a)
        let bits = GamepadWire.allButtons
        XCTAssertEqual(Set(bits.map { profile.output(for: $0) }), Set(bits))
        profile.resetButtons()
        XCTAssertEqual(bits.map { profile.output(for: $0) }, bits)
    }

    func testRoundTripOverridesAndCleanup() throws {
        var saved = PadProfiles()
        var pad = PadProfile(name: "Pad", deadzone: 0.12)
        pad.assign(GamepadWire.leftShoulder, to: GamepadWire.x)
        let game = PadProfile(name: "Game", sensitivity: 1.5)
        saved.profiles = [pad, game]
        saved.controllers["pad"] = pad.id
        saved.games["steam:1"] = game.id
        var loaded = PadProfiles(data: try JSONEncoder().encode(saved))
        XCTAssertEqual(loaded, saved)
        XCTAssertNil(loaded.resolve(controllerID: "pad#2"))
        XCTAssertEqual(loaded.resolve(controllerID: "pad", gameID: "steam:1"), game)
        loaded.remove(game.id)
        XCTAssertTrue(loaded.games.isEmpty)
        XCTAssertEqual(loaded.resolve(controllerID: "pad", gameID: "steam:1"), pad)
        loaded.games["missing"] = UUID()
        XCTAssertEqual(loaded.resolve(controllerID: "pad", gameID: "missing"), pad)
        loaded.remove(pad.id)
        XCTAssertTrue(loaded.controllers.isEmpty)
        XCTAssertEqual(PadProfiles(data: Data([0xff])), PadProfiles())
    }
}
