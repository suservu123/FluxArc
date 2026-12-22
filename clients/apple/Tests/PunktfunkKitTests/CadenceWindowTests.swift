import XCTest
@testable import PunktfunkKit

final class CadenceWindowTests: XCTestCase {
    func testTicksAndPresentationsAreIndependent() {
        let metrics = StageMetrics()
        let panel = PanelInfo(minHz: 24, maxHz: 120, granularity: 1.0 / 240)
        for _ in 0..<120 { metrics.linkTick(panel: panel) }
        for _ in 0..<89 { metrics.displayed(start: 1, end: 9000) }
        let w = metrics.drain(offset: 0)
        XCTAssertEqual(w.shown, 89)
        XCTAssertEqual(w.ticks, 120)
        XCTAssertEqual(w.panel, panel)
        XCTAssertFalse(panel.refreshesAtAnyInterval)
        let empty = metrics.drain(offset: 0)
        XCTAssertEqual(empty.ticks + empty.shown, 0)
        XCTAssertNil(empty.panel)
    }

    #if os(macOS)
    func testFlexibleHintDoesNotPinPreferredRate() {
        let range = SessionPresenter.frameRateRange(hz: 120, allowVRR: true, flexible: true)
        XCTAssertEqual(range.minimum, 24)
        XCTAssertEqual(range.maximum, 120)
        XCTAssertNil(range.preferred)
        let off = SessionPresenter.frameRateRange(hz: 120, allowVRR: false, flexible: true)
        XCTAssertEqual(off.minimum, 120)
        XCTAssertEqual(off.preferred, 120)
    }
    #endif
}
