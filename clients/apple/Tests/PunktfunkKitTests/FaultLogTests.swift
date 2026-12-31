import XCTest

@testable import PunktfunkKit

final class FaultLogTests: XCTestCase {
    private func log() -> FaultLog {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return FaultLog(url: folder.appendingPathComponent("report.txt"))
    }

    private func record(_ log: FaultLog, line: Int = 7, at seconds: TimeInterval = 0) {
        log.record(
            area: "airdrop", message: "boom", file: "Kit/AirRadio.swift", function: "start()",
            line: line, at: Date(timeIntervalSince1970: seconds))
        log.flush()
    }

    private func text(_ log: FaultLog) -> String { (try? String(contentsOf: log.url, encoding: .utf8)) ?? "" }

    private func start(_ log: FaultLog) {
        log.start()
        log.flush()
    }

    func testAHealthyStartSaysEveryAreaIsOK() {
        let log = log()
        start(log)
        XCTAssertTrue(text(log).hasPrefix("FluxArc report: all OK"))
        for area in FaultArea.allCases { XCTAssertTrue(text(log).contains("\(area.rawValue): OK"), area.rawValue) }
    }

    func testTheCrashOfTheLastRunGoesIntoTheReport() throws {
        let log = log()
        try FileManager.default.createDirectory(
            at: log.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let app = Bundle.main.executableURL?.lastPathComponent ?? "Punktfunk"
        try "SIGSEGV (bad memory access)\n0   \(app)   0x0000000100000000 openStream + 4\n"
            .write(to: log.crashURL, atomically: true, encoding: .utf8)
        log.start()
        log.flush()
        for part in ["Crash: 1 error", "Function: openStream", "SIGSEGV"] {
            XCTAssertTrue(text(log).contains(part), part)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: log.crashURL.path))
    }

    func testAnUnchangedReportIsNotWrittenAgain() throws {
        let first = log()
        start(first)
        let old = Date(timeIntervalSince1970: 0)
        try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: first.url.path)
        let second = FaultLog(url: first.url)
        start(second)
        let after = try FileManager.default.attributesOfItem(atPath: first.url.path)[.modificationDate] as? Date
        XCTAssertEqual(after, old)
    }

    func testAnErrorIsCountedInItsAreaWithFileAndFunction() {
        let log = log()
        record(log)
        for part in ["1 error\n", "Network: 1 error", "Sound: OK", "Kit/AirRadio.swift:7", "start()", "boom"] {
            XCTAssertTrue(text(log).contains(part), part)
        }
    }

    func testARepeatedErrorIsSavedOnceAMinute() {
        let log = log()
        record(log)
        record(log, at: 1)
        XCTAssertTrue(text(log).contains("Network: 1 error\n"))
        record(log, at: 61)
        XCTAssertTrue(text(log).contains("Network: 3 errors"))
        XCTAssertTrue(text(log).contains("3 times"))
    }

    func testAHealthyStartKeepsTheLastErrorsAside() {
        let first = log()
        record(first)
        let next = FaultLog(url: first.url)
        start(next)
        XCTAssertTrue(text(first).contains("all OK"))
        let old = first.url.deletingPathExtension().appendingPathExtension("old.txt")
        XCTAssertTrue(((try? String(contentsOf: old, encoding: .utf8)) ?? "").contains("boom"))
    }
}
