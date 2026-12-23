import XCTest
@testable import PunktfunkKit

final class TriggerStrengthTests: XCTestCase {
    func testScaling() {
        let e = DualSenseTriggerEffect.feedback(start: 0.3, strength: 0.8)
        XCTAssertEqual(e.scaled(1), e)
        XCTAssertEqual(e.scaled(0), .off)
        XCTAssertEqual(e.scaled(0.5), .feedback(start: 0.3, strength: 0.4))
        XCTAssertEqual(e.scaled(2), .feedback(start: 0.3, strength: 1))
    }
}
