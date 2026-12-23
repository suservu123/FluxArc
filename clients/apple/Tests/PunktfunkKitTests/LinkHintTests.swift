import XCTest
@testable import PunktfunkKit

final class LinkHintTests: XCTestCase {
    func testSpeaksAfterThreeBadSecondsAndLeavesAfterFiveGood() {
        var hint = LinkHint()
        func lossy() -> String? { hint.step(lossPct: 5, jitterMs: 1, decodeMs: 3, frameMs: 8.3) }
        func clean() -> String? { hint.step(lossPct: 0, jitterMs: 1, decodeMs: 3, frameMs: 8.3) }
        XCTAssertNil(lossy())
        XCTAssertNil(lossy())
        XCTAssertTrue(lossy()?.contains("dropping") == true)
        for _ in 0..<4 { XCTAssertNotNil(clean()) }
        XCTAssertNil(clean())
    }

    func testASlowDecoderIsNamedBeforeTheNetwork() {
        var hint = LinkHint()
        var last: String?
        for _ in 0..<3 { last = hint.step(lossPct: 5, jitterMs: 20, decodeMs: 20, frameMs: 8.3) }
        XCTAssertTrue(last?.contains("decoding") == true)
    }
}
