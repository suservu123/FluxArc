import CoreGraphics
import XCTest
@testable import PunktfunkKit

final class PadPointerTests: XCTestCase {
    func testStickMovesPastItsDeadZoneWithScreenYDown() {
        XCTAssertEqual(PadPointerMath.move(stick: CGPoint(x: 0.05, y: 0)), .zero)
        XCTAssertGreaterThan(PadPointerMath.move(stick: CGPoint(x: 1, y: 0)).dx, 0)
        XCTAssertGreaterThan(PadPointerMath.move(stick: CGPoint(x: 0, y: -1)).dy, 0)
    }
}
