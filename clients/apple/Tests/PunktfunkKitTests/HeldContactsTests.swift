import XCTest
@testable import PunktfunkKit

final class HeldContactsTests: XCTestCase {
    func testEverythingHeldIsReleasedOnceAndLaterLiftsSendNothing() {
        var held = HeldContacts<Int>()
        XCTAssertEqual([held.beginTouch(1), held.beginTouch(2)], [0, 1])
        held.press(3, by: 9)
        let released = held.releaseAll()
        XCTAssertEqual(released.touches, [0, 1])
        XCTAssertEqual(released.buttons, [3])
        XCTAssertNil(held.endTouch(1))
        XCTAssertNil(held.release(9))
        XCTAssertTrue(held.releaseAll().touches.isEmpty)
    }

    func testATouchIdIsReusedOnlyAfterItsFingerLifts() {
        var held = HeldContacts<Int>()
        _ = held.beginTouch(1)
        XCTAssertEqual(held.beginTouch(2), 1)
        XCTAssertEqual(held.endTouch(1), 0)
        XCTAssertEqual(held.beginTouch(3), 0)
    }
}
