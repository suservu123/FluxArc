import XCTest
@testable import PunktfunkKit

final class BlockingGameTests: XCTestCase {
    func testOnlyAnotherEndableGameThatIsUpBlocks() throws {
        func game(_ state: String, _ endable: Bool) throws -> RunningGame {
            try JSONDecoder().decode(
                RunningGame.self,
                from: Data(#"{"title":"t","state":"\#(state)","endable":\#(endable)}"#.utf8))
        }
        let running = ["steam:1": try game("running", true), "steam:2": try game("exited", true),
                       "steam:3": try game("running", false), "host:gamemode": try game("running", true)]
        XCTAssertEqual(LibraryShelf.blockingGame(running, opening: "host:gamemode"), "steam:1")
        XCTAssertNil(LibraryShelf.blockingGame(running, opening: "steam:1"))
    }
}
