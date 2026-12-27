#if os(macOS)
import XCTest

@testable import PunktfunkKit

final class PadMatchTests: XCTestCase {
    private let pads: [(id: UInt32, product: String)] = [
        (30, "DualSense Wireless Controller"),
        (10, "DualSense Edge Wireless Controller"),
        (20, "DualSense Wireless Controller"),
    ]

    func testTheNameNarrowsBeforeTheRankPicks() {
        XCTAssertEqual(
            DualSenseHID.match(name: "DualSense Edge Wireless Controller", rank: 0, among: pads), 10)
        XCTAssertEqual(DualSenseHID.match(name: "DualSense Wireless Controller", rank: 0, among: pads), 20)
        XCTAssertEqual(DualSenseHID.match(name: "DualSense Wireless Controller", rank: 1, among: pads), 30)
    }

    func testANameNothingCarriesFallsBackToEveryPadByRank() {
        XCTAssertEqual(DualSenseHID.match(name: "Renamed", rank: 2, among: pads), 30)
    }

    func testARankPastTheEndNamesNoPadAtAll() {
        XCTAssertNil(DualSenseHID.match(name: "DualSense Wireless Controller", rank: 2, among: pads))
        XCTAssertNil(DualSenseHID.match(name: "x", rank: 0, among: []))
    }
}
#endif
#if os(macOS)
final class PadFirmwareTests: XCTestCase {
    func testTheFirmwareReportReadsVersionAndDate() {
        var report = [UInt8](repeating: 0, count: 64)
        report[0] = 0x20
        report.replaceSubrange(1..<12, with: Array("Jun 19 2023".utf8))
        report.replaceSubrange(28..<32, with: [0x41, 0x00, 0x06, 0x01])
        XCTAssertEqual(PadRawReader.firmware(report: report), "0x01060041 · Jun 19 2023")
        report[0] = 0x05
        XCTAssertNil(PadRawReader.firmware(report: report))
        XCTAssertNil(PadRawReader.firmware(report: [0x20, 1]))
    }
}
#endif
