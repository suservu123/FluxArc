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

    func testARedialDoesNotSwitchTheDesktopAgain() {
        let first = DialTarget.resolve(
            launchID: "custom:a", resuming: false, switchesSession: true, compositor: .auto)
        XCTAssertEqual(first.launchID, "custom:a")
        let redial = DialTarget.resolve(
            launchID: "custom:a", resuming: true, switchesSession: true, compositor: .auto)
        XCTAssertNil(redial.launchID)
        XCTAssertEqual(redial.compositor, .auto)
    }

    func testTheWaitingTitleResumesAndAnotherLaunches() {
        func resumes(_ id: String?, switched: Bool = false) -> Bool {
            DialTarget.resumesWaiting(id, waiting: "custom:a", switchedSession: switched)
        }
        XCTAssertTrue(resumes(nil))
        XCTAssertTrue(resumes("custom:a", switched: true))
        XCTAssertFalse(resumes("steam:70"))
        XCTAssertTrue(resumes("host:gamemode"))
        XCTAssertFalse(resumes("host:gamemode", switched: true))
    }

    func testOnlyTheSessionCommandSwitchesTheDesktop() throws {
        func entry(_ launch: String) throws -> GameEntry {
            let json = #"{"id":"custom:a","store":"custom","title":"Desktop mode","art":{}\#(launch)}"#
            return try JSONDecoder().decode(GameEntry.self, from: Data(json.utf8))
        }
        let desktop = #","launch":{"kind":"command","value":"steamos-session-select plasma"}"#
        XCTAssertTrue(try entry(desktop).switchesSession)
        XCTAssertFalse(try entry(#","launch":{"kind":"steam_appid","value":"70"}"#).switchesSession)
        XCTAssertFalse(try entry("").switchesSession)
    }
}
