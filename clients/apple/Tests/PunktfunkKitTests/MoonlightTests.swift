import PunktfunkCore
@testable import PunktfunkKit
import CMoonlight
import XCTest

final class MoonlightTests: XCTestCase {
    func testPadEventsBecomeOneStatePerPad() {
        var input = MoonlightInput()
        XCTAssertEqual(input.calls(for: .gamepadArrival(pref: 7, pad: 0)), [.padArrival(pad: 0, mask: 1, kind: 2)])
        _ = input.calls(for: .gamepadButton(GamepadWire.a, down: true, pad: 0))
        let calls = input.calls(for: .gamepadAxis(GamepadWire.axisRT, value: 300, pad: 0))
        XCTAssertEqual(calls, [.pad(.init(buttons: GamepadWire.a, rt: 255), number: 0, mask: 1)])
        XCTAssertEqual(input.calls(for: .gamepadRemove(pad: 0)), [.pad(.init(), number: 0, mask: 0)])
    }

    func testKeysCarryHeldModifiersAndScrollKeepsFractions() {
        var input = MoonlightInput()
        _ = input.calls(for: .key(0xA2, down: true))
        XCTAssertEqual(input.calls(for: .key(0x43, down: true)), [.key(code: 0x8043, down: true, modifiers: 0x02)])
        let half = PunktfunkInputEvent.normalizedScroll(
            128, axis: 0, source: PUNKTFUNK_SCROLL_SOURCE_WHEEL, phase: PunktfunkScrollPhase(rawValue: 0))
        XCTAssertEqual(input.calls(for: half), [])
        XCTAssertEqual(input.calls(for: half), [.scroll(1, horizontal: false)])
    }

    func testAppNamesAreUnescaped() {
        let xml = "<App><AppTitle>Ratchet &amp; Clank</AppTitle><ID>2</ID></App>"
        XCTAssertEqual(MoonlightHost.apps(in: xml), [MoonlightApp(id: "2", name: "Ratchet & Clank")])
    }

    func testPairsAndLaunchesAgainstAFakeHost() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("moon-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let host = MoonlightHost(address: "127.0.0.1", directory: directory)
        try host.makeIdentity()

        let fake = Process(), input = Pipe(), output = Pipe()
        fake.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        let script = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("Fixtures/fake_gamestream_host.py")
        fake.arguments = ["-I", script.path, directory.path]
        fake.standardInput = input
        fake.standardOutput = output
        fake.standardError = FileHandle.nullDevice
        try fake.run()
        defer { fake.terminate() }
        guard String(decoding: output.fileHandleForReading.availableData, as: UTF8.self).hasPrefix("ready") else {
            throw XCTSkip("the fake host could not listen on 47989 and 47984")
        }

        XCTAssertThrowsError(try host.apps())
        XCTAssertThrowsError(try host.pair { pin in
            let wrong = String(format: "%04d", (Int(pin)! + 1) % 10000)
            input.fileHandleForWriting.write(Data((wrong + "\n").utf8))
        }) { XCTAssertEqual($0.localizedDescription, "Wrong PIN.") }
        XCTAssertFalse(host.isPaired)

        try host.pair { pin in input.fileHandleForWriting.write(Data((pin + "\n").utf8)) }
        XCTAssertTrue(host.isPaired)
        XCTAssertEqual(host.setBitrate(50_000), .unsupported, "a host without the command")
        let apps = try host.apps()
        XCTAssertEqual(host.setBitrate(50_000), .granted(50_000))
        XCTAssertEqual(host.setBitrate(400_000), .granted(100_000), "the host's own limit")
        XCTAssertEqual(apps.map(\.name), ["Desktop", "Ratchet & Clank"])

        XCTAssertThrowsError(try PunktfunkConnection(
            moonlight: host, app: apps[1], width: 1280, height: 720, refreshHz: 60, settings: EffectiveSettings())
        ) { XCTAssertTrue($0.localizedDescription.hasPrefix("Couldn't start the stream"), $0.localizedDescription) }
    }

    func testOpeningRateFitsThePictureAndTheLink() {
        func plan(_ w: Int, _ h: Int, _ fps: Int, mbps: Int, wired: Bool, remote: Bool = false) -> [Int] {
            let p = MoonlightRatePlan(
                width: w, height: h, fps: fps, hevc: true, linkMbps: mbps, wired: wired, remote: remote)
            return [p.startKbps, p.capKbps]
        }
        XCTAssertEqual(plan(2560, 1440, 120, mbps: 1000, wired: true), [70_778, 500_000])
        XCTAssertEqual(plan(3840, 2160, 120, mbps: 100, wired: true), [70_000, 70_000])
        XCTAssertEqual(plan(3840, 2160, 120, mbps: 200, wired: false), [100_000, 100_000])
        XCTAssertEqual(plan(2560, 1440, 120, mbps: 1000, wired: true, remote: true), [20_000, 500_000])
        XCTAssertEqual(plan(640, 360, 30, mbps: 0, wired: false), [5_000, 500_000])
    }

    func testOnlyAHostThatTakesRatesIsAdjusted() {
        let plan = MoonlightRatePlan(
            width: 1920, height: 1080, fps: 60, hevc: true, linkMbps: 1000, wired: true, remote: false)
        final class Log: @unchecked Sendable {
            let lock = NSLock()
            var asks: [Int] = [], stats = RTP_VIDEO_STATS()
        }
        func run(grants: Bool, seconds: Double) -> (asks: [Int], automatic: Bool) {
            let log = Log()
            let rate = MoonlightRate(
                plan: plan, mode: (1920, 1080, 60, true),
                read: { log.lock.withLock {
                    log.stats.packetCountVideo += 160
                    log.stats.packetCountFecFailed += 60
                    log.stats.byteCountReceived &+= 220_000
                    return log.stats
                } },
                ask: { kbps in
                    log.lock.withLock { log.asks.append(kbps) }
                    return grants ? .granted(kbps) : .unsupported
                })
            rate.start()
            let until = Date(timeIntervalSinceNow: seconds)
            var n: UInt64 = 0
            while Date() < until {
                n += 16_667
                rate.frame(ptsUs: n, firstUs: n + 4_000, wholeUs: n + 5_000, hostTenthsMs: 20)
                rate.lost(1)
                usleep(16_000)
            }
            rate.stop()
            return (log.lock.withLock { log.asks }, rate.now.mode == .automatic)
        }
        let taken = run(grants: true, seconds: 6)
        XCTAssertTrue(taken.automatic)
        XCTAssertEqual(taken.asks.first, plan.startKbps)
        XCTAssertLessThan(taken.asks.last ?? .max, plan.startKbps, "loss takes the rate down")
        let refused = run(grants: false, seconds: 3)
        XCTAssertFalse(refused.automatic)
        XCTAssertEqual(refused.asks, [Int](repeating: plan.startKbps, count: 3))
    }

    func testAnOutageRetriesAndTheRateStillFollowsAfterIt() {
        let plan = MoonlightRatePlan(
            width: 1920, height: 1080, fps: 60, hevc: true, linkMbps: 1000, wired: true, remote: false)
        final class Net: @unchecked Sendable {
            let lock = NSLock()
            var up = false, asks = 0, stats = RTP_VIDEO_STATS()
        }
        let net = Net()
        let rate = MoonlightRate(
            plan: plan, mode: (1920, 1080, 60, true),
            read: { net.lock.withLock { net.stats.packetCountVideo += 160; return net.stats } },
            ask: { kbps in net.lock.withLock { net.asks += 1; return net.up ? .granted(kbps) : .unanswered } })
        rate.start()
        usleep(3_500_000)
        XCTAssertEqual(net.lock.withLock { net.asks }, 3, "asks at 0, 1 and 3 s")
        XCTAssertEqual(rate.now.mode, .interrupted)
        net.lock.withLock { net.up = true }
        let until = Date(timeIntervalSinceNow: 10)
        while rate.now.mode != .automatic, Date() < until { usleep(100_000) }
        XCTAssertEqual(rate.now.mode, .automatic)
        rate.stop()
        XCTAssertEqual((1...6).map { MoonlightRate.wait(refusals: 0, silences: $0) }, [1, 2, 4, 8, 8, 8])
    }

    private final class FakeHost: @unchecked Sendable {
        let lock = NSLock()
        var running = "0", calls: [String] = [], failure: MoonlightError?
        var host: MoonlightHost {
            var host = MoonlightHost(address: "192.168.1.20")
            host.answer = { path, _ in
                try self.lock.withLock {
                    self.calls.append(path)
                    if let failure = self.failure { throw failure }
                    return path == "serverinfo"
                        ? "<root status_code=\"200\"><currentgame>\(self.running)</currentgame></root>"
                        : "<root status_code=\"200\"><sessionUrl0>rtsp://x</sessionUrl0></root>"
                }
            }
            return host
        }
    }

    func testOnlyTheConfirmedAppIsEnded() throws {
        let fake = FakeHost()
        fake.running = "7"
        XCTAssertEqual(try fake.host.runningAppID(), "7")
        XCTAssertThrowsError(try fake.host.quitApp(id: "8"))
        XCTAssertFalse(fake.calls.contains("cancel"))
        try fake.host.quitApp(id: "7")
        XCTAssertEqual(fake.calls.filter { $0 == "cancel" }.count, 1)
        fake.running = "0"
        XCTAssertNil(try fake.host.runningAppID())
    }

    func testAResumeNeverOpensAnApp() throws {
        let fake = FakeHost(), app = MoonlightApp(id: "7", name: "Desktop")
        XCTAssertThrowsError(try fake.host.launch(app, width: 1920, height: 1080, fps: 60, resuming: true)) {
            XCTAssertEqual(($0 as? MoonlightError)?.kind, .final)
        }
        fake.running = "9"
        XCTAssertThrowsError(try fake.host.launch(app, width: 1920, height: 1080, fps: 60, resuming: true)) {
            XCTAssertEqual(($0 as? MoonlightError)?.kind, .final)
        }
        XCTAssertEqual(fake.calls, ["serverinfo", "serverinfo"])
        fake.running = "7"
        _ = try fake.host.launch(app, width: 1920, height: 1080, fps: 60, resuming: true)
        XCTAssertEqual(fake.calls.last, "resume")
    }

    func testAHostWithoutRatesIsToldApartFromASilentOne() {
        let fake = FakeHost()
        XCTAssertEqual(fake.host.setBitrate(50_000), .granted(50_000))
        fake.failure = MoonlightError("no", .refused)
        XCTAssertEqual(fake.host.setBitrate(50_000), .unsupported)
        fake.failure = MoonlightError("no", .unreachable)
        XCTAssertEqual(fake.host.setBitrate(50_000), .unanswered)
    }

    func testOnlyALostLinkIsDialedAgain() {
        XCTAssertEqual(MoonlightSession.reason(terminated: 0), .hostEnded)
        XCTAssertEqual(MoonlightSession.reason(terminated: -100), .lost)
        XCTAssertEqual(MoonlightSession.reason(terminated: 60), .lost)
        XCTAssertEqual(MoonlightSession.reason(terminated: -103), .hostError)
        func route(_ reason: PunktfunkConnection.SessionEndReason) -> SessionEndRoute {
            SessionEndRoute.decide(
                phase: .streaming, reason: reason, rejection: nil, said: nil, wakeDelay: nil,
                dialed: StoredHost(name: "pc", address: "192.168.1.20"), live: Data(), shelf: false)
        }
        XCTAssertEqual(route(.lost), .lossRedial(pin: Data()))
        XCTAssertEqual(route(.local), .none)
        XCTAssertEqual(route(.hostEnded), .message(.endedByHost))
    }
}
