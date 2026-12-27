import XCTest
@testable import PunktfunkKit

final class PadWeaponTests: XCTestCase {
    func testWhenAPullFires() {
        var fire = PadTriggerFire()
        XCTAssertNil(fire.step(.bow, pull: 0.8))
        XCTAssertEqual(fire.step(.bow, pull: 0.1), .once)
        XCTAssertNil(fire.step(.bow, pull: 0.1))
        XCTAssertEqual(fire.step(.shotgun, pull: 0.8), .once)
        XCTAssertNil(fire.step(.shotgun, pull: 0.9))
        XCTAssertEqual(fire.step(.machineGun, pull: 0.5), .loop)
        XCTAssertNil(fire.step(.machineGun, pull: 0.5))
        XCTAssertEqual(fire.step(.machineGun, pull: 0), .stop)
    }
}

final class PadWeaponSoundTests: XCTestCase {
    func testEveryWeaponSoundsAndStaysInRange() throws {
        for weapon in PadWeapon.allCases where weapon != .off {
            let sound = try XCTUnwrap(weapon.haptic?.sound())
            XCTAssertEqual(sound.count, weapon.haptic?.samples().count)
            XCTAssertGreaterThan(sound.map(abs).max() ?? 0, 0.2)
            XCTAssertLessThanOrEqual(sound.map(abs).max() ?? 2, 1)
        }
        XCTAssertNil(HapticDemo.rain.sound())
    }
}
