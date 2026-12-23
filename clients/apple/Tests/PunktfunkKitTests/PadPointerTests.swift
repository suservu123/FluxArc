import CoreGraphics
import XCTest
@testable import PunktfunkKit

final class PadPointerTests: XCTestCase {
    func testTouchingOrLiftingNeverJumps() {
        let finger = CGPoint(x: 0.5, y: 0.5)
        XCTAssertEqual(PadPointerMath.move(touch: finger, last: .zero, stick: .zero), .zero)
        XCTAssertEqual(PadPointerMath.move(touch: .zero, last: finger, stick: .zero), .zero)
    }

    func testDragAndStickMoveWithScreenYDown() {
        let drag = PadPointerMath.move(touch: CGPoint(x: 0.2, y: 0.3), last: CGPoint(x: 0.1, y: 0.1), stick: .zero)
        XCTAssertGreaterThan(drag.dx, 0)
        XCTAssertLessThan(drag.dy, 0)
        XCTAssertEqual(PadPointerMath.move(touch: .zero, last: .zero, stick: CGPoint(x: 0.05, y: 0)), .zero)
        XCTAssertGreaterThan(PadPointerMath.move(touch: .zero, last: .zero, stick: CGPoint(x: 0, y: -1)).dy, 0)
    }
}
