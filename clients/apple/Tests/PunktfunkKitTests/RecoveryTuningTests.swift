import XCTest
@testable import PunktfunkKit

final class RecoveryTuningTests: XCTestCase {
    func testRetriesBoundedAndCancelledOnRecovery() {
        var retry = AnchorRetry()
        XCTAssertFalse(retry.timeout())
        retry.note(waiting: true)
        XCTAssertTrue(retry.timeout())
        XCTAssertTrue(retry.timeout())
        XCTAssertFalse(retry.timeout())
        retry.note(waiting: true)
        retry.note(waiting: false)
        XCTAssertFalse(retry.timeout())
    }

    func testLossAndMatchedNetworkWindow() {
        let m = StageMetrics()
        for n in 1...20 {
            let pts = UInt64(n * 100_000_000)
            m.received(pts, at: Int64(pts) + Int64(n + 1) * 1_000_000)
            m.host(pts, microseconds: 1000)
            m.admitted(gap: n == 5 ? 2 : 0)
        }
        let w = m.drain(offset: 0)
        XCTAssertEqual(w.lostFrames, 2)
        XCTAssertEqual(w.admittedFrames, 20)
        XCTAssertEqual(w.jitterMs, 8)
        let empty = m.drain(offset: 0)
        XCTAssertNil(empty.jitterMs)
        XCTAssertEqual(empty.lostFrames + empty.admittedFrames, 0)
    }

    func testEarlySubmitStillLimitsToOnePerSlot() {
        var policy = PresentPolicy.resolve(env: nil, vsync: false, vsyncPaced: false, adaptiveSlotPaced: true)
        policy.earlySubmit = true
        var slots = ArrivalSlots(policy: policy)
        func plan(_ pts: UInt64) -> ArrivalSlots.Plan {
            slots.plan(ptsNs: pts, dueMediaTime: nil, now: 2.99, fixedTarget: nil,
                       direct: false, refresh: 1.0 / 120, nextVsync: { _ in 3 })
        }
        guard case let .present(at, slot, _) = plan(1_000_000_000) else { return XCTFail() }
        XCTAssertNil(at)
        XCTAssertEqual(slot, 3)
        slots.presented(slot: slot)
        XCTAssertEqual(plan(1_008_333_333), .putBack)
    }
}
