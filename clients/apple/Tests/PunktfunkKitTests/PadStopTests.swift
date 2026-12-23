import CoreGraphics
import XCTest
@testable import PunktfunkKit

final class PadStopTests: XCTestCase {
    func testDPadTakesTheNearestStopThatWay() {
        let rects = [
            CGRect(x: 0, y: 100, width: 100, height: 100), // top left
            CGRect(x: 120, y: 100, width: 100, height: 100), // top right
            CGRect(x: 0, y: -20, width: 100, height: 100), // below left
        ]
        let at = CGPoint(x: 50, y: 150)
        XCTAssertEqual(PadStopMath.next(from: at, .right, among: rects), 1)
        XCTAssertEqual(PadStopMath.next(from: at, .down, among: rects), 2)
        XCTAssertNil(PadStopMath.next(from: at, .left, among: rects))
    }
}
