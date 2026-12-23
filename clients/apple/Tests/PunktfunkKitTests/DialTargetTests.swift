import XCTest
@testable import PunktfunkKit

final class DialTargetTests: XCTestCase {
    func testOnlyAGameModeRedialDropsItsLaunch() {
        let first = DialTarget.resolve(launchID: "host:gamemode", resuming: false, compositor: .auto)
        XCTAssertEqual(first.launchID, "host:gamemode")
        XCTAssertEqual(first.compositor, .auto)
        let redial = DialTarget.resolve(launchID: "host:gamemode", resuming: true, compositor: .auto)
        XCTAssertNil(redial.launchID)
        XCTAssertEqual(redial.compositor, .gamescope)
        let game = DialTarget.resolve(launchID: "steam:70", resuming: true, compositor: .auto)
        XCTAssertEqual(game.launchID, "steam:70")
    }
}
