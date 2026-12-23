#if os(macOS)
import QuartzCore
import XCTest
@testable import PunktfunkKit

final class WindowMorphTests: XCTestCase {
    func testTheShrunkPictureLandsOnTheSmallRect() {
        let small = CGRect(x: 100, y: 200, width: 400, height: 300)
        let big = CGRect(x: 0, y: 0, width: 1600, height: 900)
        for anchor in [CGPoint.zero, CGPoint(x: 0.5, y: 0.5)] {
            let t = WindowMorph.transform(small: small, big: big, anchor: anchor)
            let pivot = CGPoint(x: anchor.x * big.width, y: anchor.y * big.height)
            func land(_ x: Double, _ y: Double) -> CGPoint {
                CGPoint(x: pivot.x + (x - pivot.x) * t.m11 + t.m41, y: pivot.y + (y - pivot.y) * t.m22 + t.m42)
            }
            XCTAssertEqual(land(0, 0).x, 100, accuracy: 0.001)
            XCTAssertEqual(land(0, 0).y, 200, accuracy: 0.001)
            XCTAssertEqual(land(1600, 900).x, 500, accuracy: 0.001)
            XCTAssertEqual(land(1600, 900).y, 500, accuracy: 0.001)
        }
    }
}
#endif
