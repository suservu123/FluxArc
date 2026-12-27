import XCTest
@testable import PunktfunkKit

final class CustomRefreshTests: XCTestCase {
    func testATypedRateStaysInThePanelsRange() {
        for (typed, want) in [(75, 75), (1, 24), (-5, 24), (24, 24), (120, 120), (500, 120)] {
            XCTAssertEqual(RefreshRate.custom(typed, panelMax: 120), want, "\(typed)")
        }
    }

    func testTheLinkNeverTicksSlowerThanTheStream() {
        let mac = PanelInfo(minHz: 24, maxHz: 120, granularity: 1 / 240)
        for (stream, want) in [(24, 24), (30, 30), (33, 40), (40, 40), (45, 60), (60, 60), (75, 120), (90, 120), (120, 120)]
            as [(Float, Float)] {
            XCTAssertEqual(SessionPresenter.linkHz(stream: stream, panel: mac), want, accuracy: 0.01, "\(stream)")
        }
        for hz in 24...120 {
            let link = SessionPresenter.linkHz(stream: Float(hz), panel: mac)
            XCTAssertGreaterThanOrEqual(link, Float(hz) - 0.01)
            XCTAssertEqual((120 / link).rounded(), 120 / link, accuracy: 0.001)
        }
    }

    func testOtherPanelsKeepTheStreamsRate() {
        for panel in [PanelInfo(minHz: 48, maxHz: 144), PanelInfo(minHz: 60, maxHz: 60), PanelInfo(minHz: 0, maxHz: 0)] {
            XCTAssertEqual(SessionPresenter.linkHz(stream: 75, panel: panel), 75)
        }
    }
}
