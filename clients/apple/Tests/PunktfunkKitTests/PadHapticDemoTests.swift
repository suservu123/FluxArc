import XCTest
@testable import PunktfunkKit

final class PadHapticDemoTests: XCTestCase {
    func testEveryPatternIsAudibleAndInRange() {
        for demo in HapticDemo.allCases {
            let pcm = demo.samples()
            XCTAssertEqual(pcm.count % 2, 0, demo.rawValue)
            let peak = pcm.map(abs).max() ?? 0
            XCTAssertGreaterThan(peak, 0.2, demo.rawValue)
            XCTAssertLessThanOrEqual(peak, 1, demo.rawValue)
        }
    }

    func testLeftRightStartsOnTheLeftCoilOnly() {
        let first = HapticDemo.leftRight.samples().prefix(9600)
        XCTAssertGreaterThan(stride(from: 0, to: 9600, by: 2).map { abs(first[$0]) }.max() ?? 0, 0.5)
        XCTAssertEqual(stride(from: 1, to: 9600, by: 2).map { abs(first[$0]) }.max(), 0)
    }

    func testBluetoothReportsAreWholeAndChecksummed() {
        let reports = HapticDemo.leftRight.bluetoothReports(strength: 1)
        XCTAssertEqual(reports.count, 97)
        XCTAssertTrue(reports.suffix(3).allSatisfy { $0[10..<138].allSatisfy { $0 == 0 } })
        for (i, report) in reports.enumerated() {
            XCTAssertEqual(report.count, 142)
            XCTAssertEqual(report[0], 0x32)
            XCTAssertEqual(report[8], 0xD2)
            XCTAssertEqual(Int(report[1] >> 4), i % 16)
            let crc = DualSenseHID.crc32(seed: 0xA2, report[0..<138])
            XCTAssertEqual(Array(report[138...]), (0..<4).map { UInt8(truncatingIfNeeded: crc >> (8 * $0)) })
        }
        XCTAssertTrue(stride(from: 10, to: 74, by: 2).contains { reports[1][$0] != 0 })
        XCTAssertTrue(stride(from: 11, to: 74, by: 2).allSatisfy { reports[1][$0] == 0 })
    }

    func testBundledReportsCarryEveryBlockInOrder() {
        let two = HapticDemo.continuous.bluetoothReports(strength: 1, blocks: 2)
        for (blocks, size, id) in [(4, 334, UInt8(0x35)), (8, 547, 0x39)] {
            let many = HapticDemo.continuous.bluetoothReports(strength: 1, blocks: blocks)
            let per = blocks / 2
            XCTAssertEqual(many.count, (two.count + per - 1) / per)
            XCTAssertEqual(many[1].count, size)
            XCTAssertEqual(many[1][0], id)
            XCTAssertEqual(Int(many[1][7]), blocks)
            for chunk in 0..<per {
                let at = 8 + chunk * 130
                XCTAssertEqual(many[1][at], 0xD2)
                XCTAssertEqual(Array(many[1][at + 2..<at + 130]), Array(two[per + chunk][10..<138]))
            }
            let crc = DualSenseHID.crc32(seed: 0xA2, many[1][0..<size - 4])
            XCTAssertEqual(Array(many[1][(size - 4)...]), (0..<4).map { UInt8(truncatingIfNeeded: crc >> (8 * $0)) })
        }
    }

    func testAGapInCompletionsCountsAsAnUnderrun() {
        var stats = HapticLinkStats()
        stats.complete(sent: 0, done: 0.01, duration: 0.1)
        stats.complete(sent: 0.1, done: 0.105, duration: 0.1)
        stats.complete(sent: 0.2, done: 0.2, duration: 0.1)
        XCTAssertEqual(stats.underruns, 0)
        stats.complete(sent: 0.5, done: 0.6, duration: 0.1)
        XCTAssertEqual(stats.underruns, 1)
        XCTAssertEqual(stats.percentileMs(0.99), 100, accuracy: 0.001)
    }

    @MainActor
    func testBluetoothLinkBench() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["PF_BT_BENCH"] != nil, "needs a pad")
        let player = PadHapticPlayer()
        defer { player.close() }
        let done = expectation(description: "played")
        let playing = player.playOverBluetooth(.continuous, strength: 0) { stats in
            guard stats.finished else { return }
            print("BENCH · " + stats.summary.replacingOccurrences(of: "\n", with: " · "))
            done.fulfill()
        }
        try XCTSkipUnless(playing, "no Bluetooth pad")
        wait(for: [done], timeout: 30)
    }

    func testMotorStepsKeepSidesAndTaps() {
        let steps = HapticDemo.leftRight.motorSteps()
        XCTAssertEqual(steps.count, 50)
        XCTAssertTrue(steps.prefix(2).contains { $0.low > 0.5 })
        XCTAssertTrue(steps.prefix(2).allSatisfy { $0.high == 0 })
    }
}
