import CoreGraphics
import XCTest
@testable import PunktfunkKit

final class PadStopTests: XCTestCase {
    func testDPadTakesTheNearestStopThatWay() {
        let rects = [
            CGRect(x: 0, y: 100, width: 100, height: 100),
            CGRect(x: 120, y: 100, width: 100, height: 100),
            CGRect(x: 0, y: -20, width: 100, height: 100),
        ]
        let at = rects[0]
        XCTAssertEqual(PadStopMath.next(from: at, .right, among: rects), 1)
        XCTAssertEqual(PadStopMath.next(from: at, .down, among: rects), 2)
        XCTAssertNil(PadStopMath.next(from: at, .left, among: rects))
    }

    func testAWideRowIsNotSkipped() {
        let toggle = CGRect(x: 560, y: 200, width: 40, height: 20)
        let row = CGRect(x: 0, y: 150, width: 600, height: 30)
        let further = CGRect(x: 560, y: 100, width: 40, height: 20)
        XCTAssertEqual(PadStopMath.next(from: toggle, .down, among: [further, row]), 1)
    }

    func testLeftAndRightStayInTheirRow() {
        let button = CGRect(x: 470, y: 860, width: 66, height: 32)
        let card = CGRect(x: 1084, y: 700, width: 340, height: 148)
        XCTAssertNil(PadStopMath.next(from: button, .right, among: [card]))
        XCTAssertEqual(PadStopMath.next(from: button, .down, among: [card]), 0)
    }

    func testTheStopUnderThePointerIsTheInnermostOne() {
        let card = CGRect(x: 0, y: 0, width: 200, height: 100)
        let button = CGRect(x: 150, y: 10, width: 40, height: 20)
        XCTAssertEqual(PadStopMath.under(CGPoint(x: 160, y: 20), among: [card, button]), 1)
        XCTAssertEqual(PadStopMath.under(CGPoint(x: 20, y: 20), among: [card, button]), 0)
        XCTAssertNil(PadStopMath.under(CGPoint(x: 300, y: 20), among: [card, button]))
    }
}
