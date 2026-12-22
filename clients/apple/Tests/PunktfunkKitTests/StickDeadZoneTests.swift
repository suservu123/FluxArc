import XCTest

@testable import PunktfunkKit

final class StickDeadZoneTests: XCTestCase {
    func testOffPassesThrough() {
        let (x, y) = GamepadCapture.deadZoned(0.03, -0.02, 0)
        XCTAssertEqual(x, 0.03); XCTAssertEqual(y, -0.02)
    }

    func testInsideReadsZero() {
        let (x, y) = GamepadCapture.deadZoned(0.06, 0.06, 0.1)
        XCTAssertEqual(x, 0); XCTAssertEqual(y, 0)
    }

    func testFullDeflectionStaysFull() {
        let (x, y) = GamepadCapture.deadZoned(1, 0, 0.2)
        XCTAssertEqual(x, 1, accuracy: 1e-6); XCTAssertEqual(y, 0, accuracy: 1e-6)
    }

    func testJustOutsideStartsNearZeroAndKeepsDirection() {
        let (x, y) = GamepadCapture.deadZoned(0.11, 0.11, 0.1)  // |v| = 0.156
        XCTAssertGreaterThan(x, 0); XCTAssertEqual(x, y, accuracy: 1e-6)
        XCTAssertLessThan(hypot(x, y), 0.07)
    }
}
