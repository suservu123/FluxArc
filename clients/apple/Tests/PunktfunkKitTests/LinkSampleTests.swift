#if os(macOS)
import XCTest

@testable import PunktfunkKit

final class LinkSampleTests: XCTestCase {
    func testAResultAgesAndOneFromBeforeLaunchIsAlwaysDated() {
        let launched = Date(timeIntervalSince1970: 1_000_000)
        func age(measured: TimeInterval, seen: TimeInterval) -> String? {
            LinkSample(kbps: 1, at: launched + measured, network: "")
                .age(now: launched + seen, launched: launched)
        }
        XCTAssertNil(age(measured: 0, seen: 599))
        XCTAssertEqual(age(measured: 0, seen: 900), "15m")
        XCTAssertEqual(age(measured: -30, seen: 0), "1m")
        XCTAssertEqual(age(measured: -7200, seen: 0), "2h")
        XCTAssertEqual(age(measured: -200_000, seen: 0), "2d")
    }
}
#endif
