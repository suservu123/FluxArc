#if os(macOS)
import XCTest
@testable import PunktfunkKit

final class InstantResumeWaitTests: XCTestCase {
    @MainActor
    func testInitialPathKeepsBackoffAndWakeRacingTimerFiresOnce() async {
        var results: [Bool] = []
        let pending = InstantResumeWait { results.append($0) }
        pending.pathChanged(available: true)
        XCTAssertTrue(results.isEmpty)
        pending.ready()
        pending.ready()
        pending.pathChanged(available: false)
        pending.pathChanged(available: true)
        XCTAssertEqual(results, [false])
    }

    @MainActor
    func testOfflineWaitsForRecovery() async {
        var results: [Bool] = []
        let pending = InstantResumeWait { results.append($0) }
        pending.pathChanged(available: false)
        pending.ready()
        XCTAssertTrue(results.isEmpty)
        pending.pathChanged(available: true)
        pending.finish(timedOut: true)
        XCTAssertEqual(results, [false])
    }

    @MainActor
    func testDisconnectSuppressesQueuedEvents() async {
        let pending = InstantResumeWait { _ in XCTFail("Cancelled retry fired") }
        pending.pathChanged(available: false)
        pending.cancel()
        pending.pathChanged(available: true)
        pending.ready()
        pending.finish(timedOut: true)
    }

    @MainActor
    func testTimeoutEndsOfflineWait() async {
        var results: [Bool] = []
        let pending = InstantResumeWait { results.append($0) }
        pending.pathChanged(available: false)
        pending.finish(timedOut: true)
        pending.pathChanged(available: true)
        XCTAssertEqual(results, [true])
    }
}
#endif
