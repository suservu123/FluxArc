#if os(macOS)
import XCTest

extension GamepadUIEnvironmentTests {
    override func setUpWithError() throws {
        throw XCTSkip("The console is off on the Mac in this fork")
    }
}
#endif
