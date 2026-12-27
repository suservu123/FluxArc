#if os(macOS)
import XCTest

@testable import PunktfunkKit

final class BridgeCacheTests: XCTestCase {
    func testARouteIsReusedUntilTheNodeChanges() {
        var made = 0
        var cache = GenerationCache<Int>()
        let make = { () -> Int? in made += 1; return made }
        XCTAssertEqual(cache.value(for: "a", generation: 1, make: make), 1)
        XCTAssertEqual(cache.value(for: "a", generation: 1, make: make), 1)
        XCTAssertEqual(cache.value(for: "a", generation: 2, make: make), 2)
    }

    func testAForgottenRouteIsMadeAgain() {
        var made = 0
        var cache = GenerationCache<Int>()
        let make = { () -> Int? in made += 1; return made }
        _ = cache.value(for: "a", generation: 1, make: make)
        cache.forget("a")
        XCTAssertEqual(cache.value(for: "a", generation: 1, make: make), 2)
    }

    func testOnlyASignOutOrANewAddressChangesTheNode() {
        XCTAssertFalse(TailnetNode.replaces(nil, state: "Running", ip: "100.64.0.1"))
        XCTAssertFalse(TailnetNode.replaces("100.64.0.1", state: "Starting", ip: nil))
        XCTAssertFalse(TailnetNode.replaces("100.64.0.1", state: "Running", ip: "100.64.0.1"))
        XCTAssertTrue(TailnetNode.replaces("100.64.0.1", state: "NeedsLogin", ip: nil))
        XCTAssertTrue(TailnetNode.replaces("100.64.0.1", state: "Running", ip: "100.64.0.2"))
    }
}
#endif
