import XCTest
@testable import PunktfunkKit

final class DualSenseTriggerWireTests: XCTestCase {
    func testEffectsSurviveTheWire() {
        func back(_ effect: DualSenseTriggerEffect) -> DualSenseTriggerEffect {
            DualSenseTriggerEffect.parse(effect.wireBlock)
        }
        XCTAssertEqual(back(.off), .off)
        XCTAssertEqual(back(.feedback(start: 3.0 / 9, strength: 0.75)), .feedback(start: 3.0 / 9, strength: 0.75))
        XCTAssertEqual(back(.weapon(start: 4.0 / 9, end: 6.0 / 9, strength: 0.875)),
                       .weapon(start: 4.0 / 9, end: 6.0 / 9, strength: 0.875))
        XCTAssertEqual(back(.slope(start: 2.0 / 9, end: 8.0 / 9, startStrength: 0.25, endStrength: 0.875)),
                       .slope(start: 2.0 / 9, end: 8.0 / 9, startStrength: 0.25, endStrength: 0.875))
        guard case let .positionalVibration(amplitudes, frequency) =
            back(.vibration(start: 1.0 / 9, amplitude: 0.75, frequency: 0.5))
        else { return XCTFail("not a vibration") }
        XCTAssertEqual(amplitudes, [0] + [Float](repeating: 0.75, count: 9))
        XCTAssertEqual(frequency, 0.5, accuracy: 0.01)
    }
}
