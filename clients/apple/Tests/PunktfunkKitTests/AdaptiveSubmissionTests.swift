import XCTest
@testable import PunktfunkKit

final class AdaptiveSubmissionTests: XCTestCase {
    func testBurstAndReturnAfterSustainedRecovery() {
        var state = AdaptiveSubmission()
        for n in 0..<3 {
            state.record(dropped: true, now: Double(n) / 120)
            XCTAssertEqual(state.stabilizing, n == 2)
        }
        for n in 3...240 { state.record(dropped: false, now: Double(n) / 120) }
        XCTAssertTrue(state.stabilizing)
        for n in 241...244 { state.record(dropped: false, now: Double(n) / 120) }
        XCTAssertFalse(state.stabilizing)
    }

    func testSpacedMissesAndBursts() {
        var state = AdaptiveSubmission()
        for n in 0..<240 {
            state.record(dropped: n % 12 == 0, now: Double(n) / 120)
            XCTAssertFalse(state.stabilizing)
        }
        for n in 240..<264 { state.record(dropped: n % 4 == 0, now: Double(n) / 120) }
        XCTAssertTrue(state.stabilizing)
    }

    func testSilenceDoesNotCountAsRecovery() {
        var state = AdaptiveSubmission()
        for n in 0..<3 { state.record(dropped: true, now: Double(n) / 120) }
        for n in 0..<120 { state.record(dropped: false, now: 10 + Double(n) / 120) }
        XCTAssertTrue(state.stabilizing)
    }

    func testStableBooksGridAndStillCoalesces() {
        var policy = PresentPolicy.resolve(env: nil, vsync: false, vsyncPaced: false, adaptiveSlotPaced: true)
        policy.earlySubmit = true
        var slots = ArrivalSlots(policy: policy)
        func plan(_ pts: UInt64) -> ArrivalSlots.Plan {
            slots.plan(ptsNs: pts, dueMediaTime: nil, now: 2.99, fixedTarget: nil, direct: false,
                       refresh: 1.0 / 120, stabilize: true, nextVsync: { _ in 3 })
        }
        guard case let .present(at, slot, _) = plan(1_000_000_000) else { return XCTFail() }
        XCTAssertEqual(at, 3)
        slots.presented(slot: slot)
        XCTAssertEqual(plan(1_008_333_333), .putBack)
    }

    func testHiddenWindowAndLateCallbacksDoNotSwitch() {
        let p = ScanoutPacer()
        for n in 0..<ScanoutPacer.window {
            p.noteDirect(hold: 0.03, interval: 1.0 / 120, now: Double(n) / 120)
        }
        p.setVisible(false)
        for _ in 0..<4 { XCTAssertNil(p.noteSlot(dropped: true, stabilized: false, now: 1)) }
        p.setVisible(true)
        for _ in 0..<2 { XCTAssertNil(p.noteSlot(dropped: true, stabilized: false, now: 1)) }
        XCTAssertEqual(p.noteSlot(dropped: true, stabilized: false, now: 1), true)
        for n in 1...300 { XCTAssertNil(p.noteSlot(dropped: false, stabilized: false, now: 1 + Double(n)/120)) }
        XCTAssertTrue(p.stabilizing)
    }
}
