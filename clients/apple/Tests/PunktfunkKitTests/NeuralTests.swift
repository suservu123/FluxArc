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
        XCTAssertEqual(NeuralReading(report, mode: .quality, over: 2).summary, "Filter Quality · Loading")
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
        let single = root.appending(path: "single")
        XCTAssertEqual(try NeuralModels.copy(from: NeuralModels.place(.small, in: source), to: single), 1)
        XCTAssertTrue(NeuralModels.isWhole(NeuralModels.place(.small, in: single)))
        XCTAssertEqual(try NeuralModels.copy(from: NeuralModels.place(.ht, in: source), to: single), 0)

        let guide = root.appending(path: "guide"), fromGuide = root.appending(path: "fromGuide")
        for name in ["NeuralRendering.dlssmodel", "NeuralRendering-Small.dlssmodel"] {
            try files.createDirectory(at: guide, withIntermediateDirectories: true)
            try files.copyItem(at: NeuralModels.place(.small, in: source), to: guide.appending(path: name))
        }
        XCTAssertEqual(try NeuralModels.copy(from: guide, to: fromGuide), 2)
        XCTAssertTrue(NeuralNetwork.allCases.allSatisfy { NeuralModels.isWhole(NeuralModels.place($0, in: fromGuide)) })
    }

    func testRemovingTheModelsLeavesOtherFilesAlone() throws {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? files.removeItem(at: folder) }
        XCTAssertEqual(NeuralModels.size(in: folder), 0)
        XCTAssertNoThrow(try NeuralModels.remove(from: folder))
        for network in NeuralNetwork.allCases {
            let model = NeuralModels.place(network, in: folder)
            try files.createDirectory(at: model, withIntermediateDirectories: true)
            for part in NeuralModels.parts { try Data("four".utf8).write(to: model.appending(path: part)) }
        }
        try Data("mine".utf8).write(to: folder.appending(path: "notes.txt"))
        XCTAssertEqual(NeuralModels.size(in: folder), 16)
        try NeuralModels.remove(from: folder)
        XCTAssertEqual(NeuralModels.size(in: folder), 0)
        XCTAssertEqual(try files.contentsOfDirectory(atPath: folder.path), ["notes.txt"])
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

    func testMotionStaysEvenOnPlainClothAndSharpAtAnEdge() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let library = try device.makeLibrary(source: NeuralShaders.source, options: nil)
        let state = try device.makeComputePipelineState(function: XCTUnwrap(library.makeFunction(name: "neuralTrack")))
        let queue = try XCTUnwrap(device.makeCommandQueue())
        let wide = 160, high = 90, columns = 80, rows = 45
        func texture(_ format: MTLPixelFormat, _ w: Int, _ h: Int, _ values: [Float], _ channels: Int) -> MTLTexture {
            let shape = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: w, height: h, mipmapped: false)
            shape.usage = [.shaderRead, .shaderWrite]
            let made = device.makeTexture(descriptor: shape)!
            made.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0,
                         withBytes: values.map { Float16($0) }, bytesPerRow: w * channels * 2)
            return made
        }
        var seed: UInt64 = 7
        func random() -> Float {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Float(seed >> 40) / Float(1 << 24) - 0.5
        }
        let weave = (0..<wide * high).map { _ in random() * 0.5 }
        func picture(movedRightHalfBy shift: Int, plain: Bool) -> MTLTexture {
            texture(.r16Float, wide, high, (0..<wide * high).map { i in
                let x = i % wide, y = i / wide, from = x >= wide / 2 ? max(x - shift, wide / 2) : x
                return 0.4 + (plain ? 0 : weave[y * wide + from]) + random() * 0.012
            }, 1)
        }
        func track(_ now: () -> MTLTexture, _ captured: MTLTexture, frames: Int) -> [SIMD4<Float16>] {
            let zero = texture(.rgba16Float, columns, rows, .init(repeating: 0, count: columns * rows * 4), 4)
            let start = (0..<columns * rows * 4).map { $0 % 4 == 3 ? Float(1) : 0 }
            var last = texture(.rgba16Float, columns, rows, start, 4), next = texture(.rgba16Float, columns, rows, start, 4)
            for _ in 0..<frames {
                let buffer = queue.makeCommandBuffer()!, encoder = buffer.makeComputeCommandEncoder()!
                var scene = SIMD4<Float>.zero
                encoder.setComputePipelineState(state)
                for (i, t) in [now(), captured, zero, last, next].enumerated() { encoder.setTexture(t, index: i) }
                encoder.setBytes(&scene, length: 16, index: 0)
                encoder.dispatchThreads(MTLSize(width: columns, height: rows, depth: 1),
                                        threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1))
                encoder.endEncoding()
                buffer.commit()
                buffer.waitUntilCompleted()
                swap(&last, &next)
            }
            var out = [SIMD4<Float16>](repeating: .zero, count: columns * rows)
            last.getBytes(&out, bytesPerRow: columns * 8, from: MTLRegionMake2D(0, 0, columns, rows), mipmapLevel: 0)
            return out
        }
        func apart(_ field: [SIMD4<Float16>]) -> Float {
            var sum: Float = 0
            for y in 4..<rows - 4 { for x in 4..<columns - 5 {
                let a = field[y * columns + x], b = field[y * columns + x + 1]
                sum += hypot(Float(a.x - b.x) * Float(wide), Float(a.y - b.y) * Float(high))
            } }
            return sum / Float((rows - 8) * (columns - 9))
        }
        let cloth = track({ picture(movedRightHalfBy: 0, plain: true) }, picture(movedRightHalfBy: 0, plain: true), frames: 24)
        print("plain cloth, pixels between neighbours:", apart(cloth))
        XCTAssertLessThan(apart(cloth), 0.6)

        let edge = track({ picture(movedRightHalfBy: 1, plain: false) }, picture(movedRightHalfBy: 0, plain: false), frames: 8)
        func shift(_ x: Int) -> Float { Float(edge[rows / 2 * columns + x].x) * Float(wide) }
        XCTAssertEqual(shift(columns / 2 - 6), 0, accuracy: 0.3)
        XCTAssertEqual(shift(columns / 2 + 6), -1, accuracy: 0.3)
    }

    func testTheShortcutTurnsTheFilterOffAndBackToItsMode() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let name = "neural-toggle-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        for (start, back) in [(NeuralMode.quality, NeuralMode.quality), (.off, .auto)] {
            var settings = NeuralSettings()
            settings.mode = start
            let gate = NeuralGate()
            gate.open(device: device, settings: settings, hz: 60)
            if start == .off { gate.toggle(remembering: defaults) }
            gate.toggle(remembering: defaults)
            XCTAssertEqual(NeuralSettings.stored(defaults).mode, .off)
            XCTAssertNil(gate.reading(over: 1))
            gate.toggle(remembering: defaults)
            XCTAssertEqual(NeuralSettings.stored(defaults).mode, back)
            XCTAssertNotNil(gate.reading(over: 1))
        }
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
