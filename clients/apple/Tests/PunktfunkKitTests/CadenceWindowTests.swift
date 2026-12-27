import XCTest
@testable import PunktfunkKit

final class CadenceWindowTests: XCTestCase {
    func testScreenNowFollowsTheFramesOnGlass() {
        let panel = PanelInfo(minHz: 24, maxHz: 120, granularity: 1.0 / 240)
        func hz(_ gapsMs: [Double]) -> Double? {
            let metrics = StageMetrics()
            metrics.linkTick(panel: panel)
            var time = 1_000_000_000.0
            for gap in gapsMs {
                metrics.displayed(start: 1, end: Int64(time))
                time += gap * 1e6
            }
            return metrics.drain(offset: 0).screenHz
        }
        XCTAssertEqual(hz(Array(repeating: 1000 / 60, count: 60)) ?? 0, 60, accuracy: 0.1)
        XCTAssertEqual(hz(Array(repeating: 1000 / 120, count: 120)) ?? 0, 120, accuracy: 0.1)
        XCTAssertEqual(hz((0..<60).map { $0 % 10 == 0 ? 25 : 1000 / 60 }) ?? 0, 60, accuracy: 0.1)
        XCTAssertEqual(hz(Array(repeating: 100, count: 10)) ?? 0, 24, accuracy: 0.1)
        XCTAssertNil(hz([16, 16]))
    }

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
