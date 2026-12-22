#if os(macOS)
import XCTest
@testable import PunktfunkKit

final class StreamBoostTests: XCTestCase {
    func testHoldsOnlyAfterRepeatedPressure() {
        var guardState = StabilityGuard()
        XCTAssertFalse(guardState.observe(jitter: 15, lossPercent: 0, queue: nil))
        XCTAssertFalse(guardState.observe(jitter: nil, lossPercent: 0, queue: nil))
        XCTAssertFalse(guardState.observe(jitter: 12, lossPercent: 0, queue: nil))
        XCTAssertTrue(guardState.observe(jitter: nil, lossPercent: 1, queue: nil))
        XCTAssertTrue(guardState.observe(jitter: 0, lossPercent: 0, queue: 30))
        XCTAssertFalse(guardState.observe(jitter: 11.9, lossPercent: 0.9, queue: 29))
        XCTAssertFalse(guardState.observe(jitter: 100, lossPercent: 0, queue: nil))
    }

    @MainActor
    func testPassiveDiscoveryRestoresOnlyActiveBrowsers() {
        let home = HostDiscovery()
        let closed = HostDiscovery()
        defer {
            home.stop()
            closed.stop()
            HostDiscovery.setQuiet(false)
        }
        home.start(passive: true)
        HostDiscovery.setQuiet(true)
        home.refreshIfRunning()
        XCTAssertFalse(home.isScanning)
        closed.start(passive: true)
        closed.stop()
        HostDiscovery.setQuiet(false)
        home.refreshIfRunning()
        closed.refreshIfRunning()
        XCTAssertTrue(home.isScanning)
        XCTAssertFalse(closed.isScanning)
    }

    func testPathClassification() throws {
        let data = Data(#"{"Peer":{"A":{"DNSName":"one.ts.net.","CurAddr":"192.0.2.1:1234","Active":true,"Relay":"abc"},"B":{"DNSName":"two.ts.net.","Active":true,"Relay":"abc"},"C":{"DNSName":"three.ts.net.","Active":false,"Relay":"abc"}}}"#.utf8)
        let peers = try XCTUnwrap(TailnetNode.parse(data)?.peers)
        XCTAssertEqual(peers.first { $0.name == "one" }?.path, .direct)
        XCTAssertEqual(peers.first { $0.name == "two" }?.path, .relay)
        XCTAssertEqual(peers.first { $0.name == "three" }?.path, .idle)
    }
}
#endif
