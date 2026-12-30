import CoreGraphics
import XCTest
@testable import PunktfunkKit

final class LastInputTests: XCTestCase {
    func testTheHintFollowsTheLastDevice() {
        var input = LastInput()
        XCTAssertFalse(input.isPad)
        input.pad(mouse: CGPoint(x: 100, y: 100))
        XCTAssertTrue(input.isPad)
        for x in [103, 97, 110, 100] { input.mouse(CGPoint(x: x, y: 100), clicked: false) }
        XCTAssertTrue(input.isPad, "a nudged desk is not a choice")
        input.mouse(CGPoint(x: 130, y: 100), clicked: false)
        XCTAssertFalse(input.isPad)
        input.pad(mouse: CGPoint(x: 130, y: 100))
        input.mouse(CGPoint(x: 130, y: 100), clicked: true)
        XCTAssertFalse(input.isPad)
        input.pad(mouse: .zero)
        input.unplugged()
        XCTAssertFalse(input.isPad)
    }

    func testThePadsOwnPointerIsNotTheMouse() {
        var input = LastInput()
        for x in stride(from: 0, to: 900, by: 60) { input.pad(mouse: CGPoint(x: x, y: 0)) }
        input.mouse(CGPoint(x: 840, y: 0), clicked: false)
        XCTAssertTrue(input.isPad)
    }
}
