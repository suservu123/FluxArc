#if os(macOS)
import XCTest
import PunktfunkKit

final class LibraryHostLayoutTests: XCTestCase {
    func testMacLibraryKeepsGamesWithoutPromotionalRows() {
        let original = LibrarySectionLayout(stored: nil)
        XCTAssertEqual(original.forHostLibrary.visible, [.favorites, .launchers, .games])
        XCTAssertTrue(original.visible.contains(.recent))
        let custom = LibrarySectionLayout(stored: "games,recent,-favorites,desktops,launchers").forHostLibrary
        XCTAssertEqual(custom.visible, [.games, .launchers])
        XCTAssertEqual(LibrarySectionLayout(stored: custom.stored).forHostLibrary, custom)
    }
}
#endif
