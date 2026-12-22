// The Mac fork switches the console off, so upstream's rule tests cannot hold here. Kept in its
// own file so an upstream change to those tests still merges.
#if os(macOS)
import XCTest

extension GamepadUIEnvironmentTests {
    override func setUpWithError() throws {
        throw XCTSkip("The console is off on the Mac in this fork")
    }
}
#endif
