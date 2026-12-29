#if os(macOS)
import CoreVideo
import Metal
import XCTest
@testable import PunktfunkKit
import PunktfunkShared

final class NeuralTests: XCTestCase {
    func testSettingsDefaultOffAndClampDamagedValues() throws {
        let name = "neural-tests-\(UUID().uuidString)"
        let store = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        XCTAssertEqual(NeuralSettings.stored(store), NeuralSettings())
        XCTAssertEqual(NeuralSettings.stored(store).mode, .off)
        store.set("nonsense", forKey: NeuralSettings.modeKey)
        store.set(7.0, forKey: NeuralSettings.strengthKey)
        XCTAssertEqual(NeuralSettings.stored(store).mode, .off)
        XCTAssertEqual(NeuralSettings.stored(store).strength, 2)
        store.set("quality", forKey: NeuralSettings.modeKey)
        XCTAssertEqual(EffectiveSettings(defaults: store).neural.mode, .quality)
    }

    func testGovernorGivesWayBeforeTheFramesDo() {
        var governor = NeuralGovernor(mode: .quality, adaptive: true, hz: 60)
        XCTAssertEqual(governor.plan.height, 540)
        var now = 0.0
        var heights = [540]
        while now < 60, !governor.isPaused {
            now += 1.0 / 60
            governor.composed(in: 0.016, at: now)
            if governor.plan.height != heights.last { heights.append(governor.plan.height) }
        }
        XCTAssertEqual(heights, [540, 432, 360])
        XCTAssertTrue(governor.isPaused)
        XCTAssertFalse(governor.mayStart(at: now))
        XCTAssertTrue(governor.isResting(at: now + 1))
        XCTAssertFalse(governor.isResting(at: now + 11))
    }

    func testAutoPicksTheModeFromTheStreamWidth() {
        for (width, mode) in [(3840, NeuralMode.performance), (3456, .performance), (3440, .performance),
                              (2561, .performance), (2560, .balanced), (1921, .balanced), (1920, .quality),
                              (1280, .quality)] {
            XCTAssertEqual(NeuralMode.auto.fitting(width: width), mode, "\(width)")
            XCTAssertEqual(NeuralMode.balanced.fitting(width: width), .balanced)
            XCTAssertEqual(NeuralMode.off.fitting(width: width), .off)
        }
    }

    func testOverlayShowsTheAddedDelayAndTheAIRate() {
        var report = NeuralStage.Report()
        report.state = "Loading"
        XCTAssertEqual(NeuralReading(report, mode: .quality, over: 2).summary, "Neural Quality · Loading")
        report.composeMs = [2, 4]
        report.gpuMs = [1, 2]
        XCTAssertEqual(NeuralReading(report, mode: .quality, over: 2).values, "+3.0 ms")
        report.inferences = 15
        report.inferenceMs = 1500
        let reading = NeuralReading(report, mode: .quality, over: 2)
        XCTAssertEqual(reading.values, "+3.0 ms · AI 7.5/s")
        XCTAssertTrue(reading.detail.contains("AI 100 ms"))
    }

    func testGovernorNeverClimbsPastItsMode() {
        for (mode, top) in [(NeuralMode.quality, 540), (.balanced, 432), (.performance, 432)] {
            var governor = NeuralGovernor(mode: mode, adaptive: true, hz: 60)
            for frame in 1...3600 { governor.composed(in: 0.003, at: Double(frame) / 60) }
            XCTAssertEqual(governor.plan.height, top, "\(mode)")
        }
    }

    func testAFixedGovernorNeverMoves() {
        var governor = NeuralGovernor(mode: .quality, adaptive: false, hz: 120)
        for frame in 1...3600 { governor.composed(in: 0.05, at: Double(frame) / 120, thermal: .critical) }
        XCTAssertEqual(governor.plan, NeuralPlan(network: .ht, height: 540))
        XCTAssertFalse(governor.isPaused)
    }

    func testOnlyWholeModelsAreCopiedAndACopyReplacesTheOldOne() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? files.removeItem(at: root) }
        let source = root.appending(path: "source"), target = root.appending(path: "target")
        for (network, parts) in [(NeuralNetwork.small, NeuralModels.parts), (.ht, ["manifest.json"])] {
            let model = NeuralModels.place(network, in: source)
            try files.createDirectory(at: model, withIntermediateDirectories: true)
            for part in parts { try Data("one".utf8).write(to: model.appending(path: part)) }
        }
        XCTAssertEqual(try NeuralModels.copy(from: source, to: target), 1)
        let weights = NeuralModels.place(.small, in: target).appending(path: "weights.safetensors")
        try Data("two".utf8).write(to: NeuralModels.place(.small, in: source).appending(path: "weights.safetensors"))
        XCTAssertEqual(try NeuralModels.copy(from: source, to: target), 1)
        XCTAssertEqual(try String(contentsOf: weights, encoding: .utf8), "two")
        XCTAssertEqual(try files.contentsOfDirectory(atPath: target.path), ["Small.dlssmodel"])
    }

    func testRegionStaysInsideThePictureAndHoldsStill() {
        let edge = CharacterFinder.region(around: CGRect(x: 0.85, y: 0.8, width: 0.15, height: 0.2))
        XCTAssertGreaterThanOrEqual(edge.x, 0)
        XCTAssertLessThanOrEqual(edge.x + edge.z, 1.0001)
        XCTAssertLessThanOrEqual(edge.y + edge.w, 1.0001)
        XCTAssertEqual(CharacterFinder.settle(from: edge, to: edge + SIMD4(0.005, 0, 0, 0)), edge)
    }

    func testPeopleKeepTheirPlaceAndLeaveAfterFourMisses() {
        let left = SIMD4<Float>(0.1, 0.1, 0.2, 0.2), right = SIMD4<Float>(0.7, 0.1, 0.2, 0.2)
        var (people, misses) = CharacterFinder.follow([nil, nil], misses: [0, 0], seen: [left, right])
        XCTAssertEqual(people, [left, right])
        (people, misses) = CharacterFinder.follow(people, misses: misses, seen: [right, left])
        XCTAssertEqual(people, [left, right])
        for _ in 0..<3 { (people, misses) = CharacterFinder.follow(people, misses: misses, seen: [right]) }
        XCTAssertEqual(people, [left, right])
        (people, misses) = CharacterFinder.follow(people, misses: misses, seen: [right])
        XCTAssertEqual(people, [nil, right])
    }

    func testEveryKernelBuildsForEveryPictureKind() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        XCTAssertEqual(NeuralStage.brokenKinds(on: device), [])
    }

    func testWithoutAModelFramesPassThroughUntouched() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let gate = NeuralGate()
        gate.open(device: device, settings: NeuralSettings(), hz: 60)
        var made: CVPixelBuffer?
        CVPixelBufferCreate(nil, 1280, 720, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, nil, &made)
        let image = try XCTUnwrap(made)
        let frame = ReadyFrame(ptsNs: 5, receivedNs: 6, decodedNs: 7, image: .video(image, isHDR: false), flags: 8, frameIndex: 9)
        let shown = expectation(description: "shown")
        gate.pass(frame) {
            guard case .video(let same, _) = $0.image else { return }
            XCTAssertTrue(same === image)
            XCTAssertEqual([$0.ptsNs, UInt64($0.flags), UInt64($0.frameIndex)], [5, 8, 9])
            shown.fulfill()
        }
        wait(for: [shown], timeout: 1)
        XCTAssertNil(gate.reading(over: 1))
    }
}
#endif
