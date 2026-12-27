import XCTest
@testable import PunktfunkKit

final class PadRawStateTests: XCTestCase {
    func testEdgeTriggerStopsOnBothLinks() {
        for (id, base, count) in [(UInt8(0x01), 1, 64), (0x31, 2, 78)] {
            var report = [UInt8](repeating: 0, count: count)
            report[0] = id
            report[base + 49] = 0x90
            let state = PadRawState(report: report)
            XCTAssertEqual(state?.leftStop, 1)
            XCTAssertEqual(state?.rightStop, 2)
        }
        XCTAssertNil(PadRawState(report: [0x01, 0, 0, 0, 0, 0, 0, 0, 0, 0]))
    }
}
