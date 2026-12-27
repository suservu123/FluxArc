#if os(macOS)
import CoreVideo
import XCTest
@testable import PunktfunkKit

final class LiveCostTests: XCTestCase {
    private func cpuSeconds() -> Double {
        var use = rusage()
        getrusage(RUSAGE_SELF, &use)
        func s(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1e6 }
        return s(use.ru_utime) + s(use.ru_stime)
    }

    func testCost() throws {
        guard ProcessInfo.processInfo.environment["PUNKTFUNK_LIVE_BENCH"] != nil,
              let server = ProcessInfo.processInfo.environment["PUNKTFUNK_LIVE_URL"]
        else { throw XCTSkip("benchmark") }
        final class Marker {}
        let marker = Marker()
        let source = ObjectIdentifier(marker)
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(
            nil, 1920, 1080, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
            [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary] as CFDictionary, &buffer)
        let image = try XCTUnwrap(buffer)
        let live = LiveBroadcaster()
        final class Count: @unchecked Sendable { var n = 0 }
        let shown = Count()
        live.onPreview = { _, _ in shown.n += 1 }
        live.attach(source)

        func run(_ name: String) {
            shown.n = 0
            let cpu = cpuSeconds(), start = Date()
            while Date().timeIntervalSince(start) < 6 {
                live.video(image, from: source)
                RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 60))
            }
            let wall = Date().timeIntervalSince(start)
            print(String(format: "COST %@: cpu %.1f%% of one core, preview %.0f fps",
                         name, (cpuSeconds() - cpu) / wall * 100, Double(shown.n) / wall))
        }

        run("idle (no panel)")
        live.setPreview(.init(height: 1080))
        run("preview only")
        let on = expectation(description: "live")
        live.onState = { if $0 == .live { on.fulfill() } }
        live.start(.init(destinations: [.init(name: "test", server: server, key: "test")]), source: source)
        wait(for: [on], timeout: 10)
        run("live 1080p60 + preview")
        live.setPreview(nil)
        run("live 1080p60, panel closed")
        live.stop()
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
    }
}
#endif
