#if os(macOS)
import CoreVideo
import Foundation
import Metal
import PunktfunkShared
import QuartzCore
import os
import simd

// MARK: - neuralLog
// The filter stage: takes a frame, adds detail, returns a frame.
private let neuralLog = ClientLog(category: "neural")

private struct FrameUniform {
    var r0 = SIMD4<Float>(), r1 = SIMD4<Float>(), r2 = SIMD4<Float>()
    var y0 = SIMD4<Float>(), y1 = SIMD4<Float>(), y2 = SIMD4<Float>()
    var size = SIMD4<Float>()
    var blend = SIMD4<Float>(), control = SIMD4<Float>()
}

private struct BakeUniform {
    var region, oldRegion, control: SIMD4<Float>
}
// End: neuralLog

// MARK: - NeuralStage
// The filter stage itself. Links: NeuralEngine.swift, CharacterFinder.swift, NeuralGovernor.swift,
// NeuralShaders.swift.
public final class NeuralStage: @unchecked Sendable {
    // MARK: - State
    // Types, kernels and buffers of the stage. Links: NeuralEngine.swift, NeuralGovernor.swift,
    // NeuralSettings.swift, CharacterFinder.swift.
    public struct Report: Sendable {
        public var network = "", width = 0, height = 0
        public var inferences = 0
        public var inferenceMs = 0.0, composeMs: [Double] = [], gpuMs: [Double] = []
        public var frames = 0, enhanced = 0, bypassed = 0, cuts = 0
        public var ageMs = 0.0, found = false, memory: Int64 = 0
        public var state = ""
    }

    private enum Kernel: String, CaseIterable {
        case luma, motion, median, track, still, stats, capture, difference, bake, select, gather, apply
    }

    private final class Capture {
        let color: CVPixelBuffer
        let colorView: Plane
        let region: SIMD4<Float>
        let pyramid: MTLTexture
        var track, spareTrack, pick, sparePick: MTLTexture
        var hasPick = false, isStill = true
        var historyTrack: MTLTexture?
        var residual: MTLTexture?
        var slot = 0
        let time: Double

        init(color: Plane, region: SIMD4<Float>, pyramid: MTLTexture,
             track: MTLTexture, spareTrack: MTLTexture, pick: MTLTexture, sparePick: MTLTexture, time: Double) {
            self.color = color.buffer
            colorView = color
            self.region = region
            self.pyramid = pyramid
            self.track = track; self.spareTrack = spareTrack
            self.pick = pick; self.sparePick = sparePick
            self.time = time
        }
    }

    private struct Plane {
        let buffer: CVPixelBuffer
        let holder: CVMetalTexture
        var texture: MTLTexture { CVMetalTextureGetTexture(holder)! }
    }

    private struct Sizes: Equatable {
        var width = 0, height = 0, format: OSType = 0, hdr = false
    }

    private struct Flags: Equatable, Sendable {
        var hdr = false, fullChroma = false, wide = false
    }

    private final class Kernels: @unchecked Sendable {
        let table: [Kernel: MTLComputePipelineState]
        init?(device: MTLDevice, library: MTLLibrary, flags wanted: Flags) {
            let values = MTLFunctionConstantValues()
            var flags = [wanted.hdr, wanted.fullChroma, wanted.wide]
            values.setConstantValues(&flags, type: .bool, range: 0..<3)
            var table: [Kernel: MTLComputePipelineState] = [:]
            for kernel in Kernel.allCases {
                do {
                    let name = "neural" + kernel.rawValue.prefix(1).uppercased() + kernel.rawValue.dropFirst()
                    table[kernel] = try device.makeComputePipelineState(
                        function: library.makeFunction(name: name, constantValues: values))
                } catch {
                    neuralLog.error("kernel \(kernel.rawValue, privacy: .public): \(error, privacy: .public)")
                    return nil
                }
            }
            self.table = table
        }
    }

    public static let maximumAge = 1.1
    static let cutShare: Float = 0.2

    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let library: MTLLibrary
    private let cache: CVMetalTextureCache
    private let settings: NeuralSettings
    private let lock = NSLock()
    private let loader = DispatchQueue(label: "fluxarc.neural.loader", qos: .userInitiated)
    private let finder = CharacterFinder()

    private var kernels: Kernels?
    private var flags: Flags?
    private var sizes = Sizes()
    private var governor: NeuralGovernor
    private var engine: NeuralEngine?
    private var spares: [String: [MTLTexture]] = [:]
    private var pools: [String: CVPixelBufferPool] = [:]
    private var lastPyramid: MTLTexture?
    private var motion: MTLTexture?, spareMotion: MTLTexture?, rawMotion: MTLTexture?
    private var pending: Capture?
    private var shown: [Capture?] = [nil, nil, nil]
    private var gathered: MTLTexture?
    private var inferring = false
    private var needsReset = true
    private var level = 0.0, lastTime = 0.0
    private var frames = 0, inFlight = 0
    private var stopped = false
    private var report = Report()
    private var blank: MTLTexture?

    public static var isInstalled: Bool { NeuralEngine.isInstalled(.small) || NeuralEngine.isInstalled(.ht) }

    public init?(device: MTLDevice, settings: NeuralSettings, hz: Double, plan: NeuralPlan? = nil) {
        guard settings.mode != .off, let queue = device.makeCommandQueue() else { return nil }
        var made: CVMetalTextureCache?
        CVMetalTextureCacheCreate(nil, nil, device, nil, &made)
        guard let cache = made else { return nil }
        do { library = try device.makeLibrary(source: NeuralShaders.source, options: nil) } catch {
            neuralLog.error("library: \(error, privacy: .public)")
            return nil
        }
        self.device = device
        self.queue = queue
        self.cache = cache
        self.settings = settings
        queue.label = "fluxarc.neural"
        governor = NeuralGovernor(mode: settings.mode, adaptive: settings.adaptive, hz: hz, plan: plan)
        let wanted = governor.plan.network
        let network = NeuralEngine.isInstalled(wanted) ? wanted : wanted == .small ? .ht : .small
        report.network = network.rawValue
        report.state = "Loading"
        guard NeuralEngine.isInstalled(network) else { return nil }
        let first = governor.plan
        loader.async { [weak self] in
            let engine = NeuralEngine(network: network)
            engine?.warm(first)
            guard let self else { return }
            lock.withLock {
                self.engine = self.stopped ? nil : engine
                self.report.state = engine == nil ? "Model error" : "Running"
            }
            if engine == nil { neuralLog.error("model \(network.rawValue, privacy: .public) did not load") }
        }
    }
    // End: State

    // MARK: - Lifecycle
    // Stopping and draining. Links: NeuralShaders.swift.
    static func brokenKinds(on device: MTLDevice) -> [String] {
        guard let library = try? device.makeLibrary(source: NeuralShaders.source, options: nil) else { return ["library"] }
        return (0..<8).compactMap {
            let flags = Flags(hdr: $0 & 1 != 0, fullChroma: $0 & 2 != 0, wide: $0 & 4 != 0)
            return Kernels(device: device, library: library, flags: flags) == nil ? "\(flags)" : nil
        }
    }

    public func stop() {
        lock.withLock {
            stopped = true
            engine = nil
            pending = nil; shown = [nil, nil, nil]; gathered = nil
        }
    }

    public func drain() -> Report {
        lock.withLock {
            var out = report
            out.width = governor.plan.width
            out.height = governor.plan.height
            out.memory = engine?.memoryBytes ?? 0
            out.found = finder.latest.found
            if governor.isPaused { out.state = "Paused, GPU busy" }
            report = Report(network: report.network, state: report.state)
            return out
        }
    }
    // End: Lifecycle

    // MARK: - One frame
    // Accepts a frame and handles finished network runs. Links: NeuralEngine.swift.
    public func submit(_ source: CVPixelBuffer, isHDR: Bool, enhance: Bool = true,
                       then deliver: @escaping @Sendable (CVPixelBuffer) -> Void) {
        let started = CACurrentMediaTime()
        lock.lock()
        guard enhance, !stopped, inFlight < 3, prepare(source, isHDR: isHDR), engine != nil,
              level > 0 || !governor.isResting(at: started), let output = output(for: source),
              let buffer = queue.makeCommandBuffer(),
              let work = encode(source, into: output, buffer: buffer, at: started)
        else {
            report.frames += 1
            report.bypassed += 1
            let waits = inFlight > 0
            let barrier = waits ? queue.makeCommandBuffer() : nil
            lock.unlock()
            guard let barrier else { return deliver(source) }
            barrier.addCompletedHandler { _ in deliver(source) }
            barrier.commit()
            return
        }
        inFlight += 1
        frames += 1
        report.frames += 1
        if work.enhanced { report.enhanced += 1 }
        lock.unlock()
        buffer.addCompletedHandler { [self] done in
            withExtendedLifetime(work.keep) {}
            deliver(done.status == .completed ? output : source)
            finished(done, started: started, launch: work.launch, statistics: work.statistics)
        }
        buffer.commit()
    }

    private struct Encoded: @unchecked Sendable {
        var keep: [Any]
        var launch: Capture?
        var statistics: MTLBuffer
        var enhanced: Bool
    }

    private func finished(_ buffer: MTLCommandBuffer, started: Double, launch: Capture?, statistics: MTLBuffer) {
        let now = CACurrentMediaTime()
        let changed = statistics.contents().load(as: SIMD4<Float>.self).z
        lock.lock()
        inFlight -= 1
        if report.composeMs.count > 7200 { report.composeMs = []; report.gpuMs = [] }
        report.composeMs.append((now - started) * 1000)
        report.gpuMs.append((buffer.gpuEndTime - buffer.gpuStartTime) * 1000)
        governor.composed(in: now - started, at: now, thermal: ProcessInfo.processInfo.thermalState)
        if changed > Self.cutShare {
            report.cuts += 1
            shown = [nil, nil, nil]
            gathered = nil
            needsReset = true
        }
        let engine = engine
        if launch != nil { needsReset = false }
        if launch != nil, engine == nil || buffer.status != .completed { inferring = false; pending = nil }
        lock.unlock()
        guard let launch, let engine, buffer.status == .completed else { return }
        let begun = CACurrentMediaTime()
        engine.infer(launch.color) { [weak self] result in
            self?.received(result, for: launch, begun: begun)
        }
    }

    private func received(_ result: NeuralResult?, for capture: Capture, begun: Double) {
        lock.lock()
        defer { lock.unlock() }
        inferring = false
        let now = CACurrentMediaTime()
        guard !stopped, pending === capture else { return }
        pending = nil
        guard let result, let after = plane(result.image, 0, .rgba16Float), let buffer = queue.makeCommandBuffer(),
              let table = kernels?.table
        else {
            governor.finished(inference: 1, at: now)
            needsReset = true
            return
        }
        report.inferences += 1
        report.inferenceMs += (now - begun) * 1000
        report.ageMs += (now - capture.time) * 1000
        governor.finished(inference: now - begun, at: now)
        let width = after.texture.width, height = after.texture.height
        let difference = texture("difference", width, height, mips: 5)
        let residual = texture("residual", width, height)
        run(buffer, table[.difference]!, [capture.colorView.texture, after.texture, difference], width, height)
        if let blit = buffer.makeBlitCommandEncoder() {
            blit.generateMipmaps(for: difference)
            blit.endEncoding()
        }
        let old = shown[capture.slot]
        let hasHistory = old?.residual != nil && capture.historyTrack != nil
        var bake = BakeUniform(
            region: capture.region, oldRegion: old?.region ?? capture.region,
            control: SIMD4(Float(settings.characterDetail), Float(settings.stability), hasHistory ? 1 : 0, 1 + 0.4 * Float(settings.characterDetail)))
        let empty = emptyTexture()
        run(buffer, table[.bake]!, [
            difference, capture.colorView.texture,
            hasHistory ? old!.residual! : empty, hasHistory ? old!.colorView.texture : empty,
            hasHistory ? capture.historyTrack! : empty, residual,
        ], width, height) { $0.setBytes(&bake, length: MemoryLayout<BakeUniform>.stride, index: 0) }
        let historyTrack = capture.historyTrack
        capture.historyTrack = nil
        capture.residual = residual
        shown[capture.slot] = capture
        buffer.addCompletedHandler { [weak self] _ in
            withExtendedLifetime((after, old)) {}
            self?.lock.withLock {
                self?.recycle(difference)
                if let historyTrack { self?.recycle(historyTrack) }
                if let old { self?.recycle(old) }
            }
        }
        buffer.commit()
    }

    private func recycle(_ capture: Capture) {
        for texture in [capture.pyramid, capture.track, capture.spareTrack, capture.pick, capture.sparePick] { recycle(texture) }
        if let residual = capture.residual { recycle(residual) }
    }
    // End: One frame

    // MARK: - GPU work
    // Encodes tracking and composing for one frame. Links: CharacterFinder.swift,
    // MetalVideoPresenter.swift.
    private func encode(_ source: CVPixelBuffer, into output: CVPixelBuffer, buffer: MTLCommandBuffer, at now: Double) -> Encoded? {
        let wide = MetalVideoPresenter.tenBitBuffer(source)
        guard let table = kernels?.table,
              let luma = plane(source, 0, wide ? .r16Unorm : .r8Unorm), let chroma = plane(source, 1, wide ? .rg16Unorm : .rg8Unorm),
              let outLuma = plane(output, 0, wide ? .r16Unorm : .r8Unorm), let outChroma = plane(output, 1, wide ? .rg16Unorm : .rg8Unorm),
              let statistics = device.makeBuffer(length: 16, options: .storageModeShared),
              let motion, let spareMotion, let rawMotion
        else { return nil }
        let step = min(max(now - lastTime, 0), 0.1)
        lastTime = now
        let width = luma.texture.width, height = luma.texture.height
        let gridWidth = motion.width, gridHeight = motion.height
        var frame = uniform(source, wide: wide)
        func bytes(_ encoder: MTLComputeCommandEncoder) {
            encoder.setBytes(&frame, length: MemoryLayout<FrameUniform>.stride, index: 0)
        }

        let pyramid = texture("pyramid", width / 4, height / 4, format: .r16Float, mips: 5)
        run(buffer, table[.luma]!, [luma.texture, pyramid], pyramid.width, pyramid.height, bytes)
        if let blit = buffer.makeBlitCommandEncoder() {
            blit.generateMipmaps(for: pyramid)
            blit.endEncoding()
        }
        let before = lastPyramid
        if let before {
            run(buffer, table[.motion]!, [pyramid, before, motion, rawMotion], gridWidth, gridHeight)
            run(buffer, table[.median]!, [rawMotion, spareMotion], gridWidth, gridHeight)
        } else {
            run(buffer, table[.still]!, [spareMotion], gridWidth, gridHeight)
        }
        run(buffer, table[.stats]!, [spareMotion, pyramid], 1, 1) { $0.setBuffer(statistics, offset: 0, index: 0) }
        self.motion = spareMotion
        self.spareMotion = motion
        let moved = spareMotion
        lastPyramid = pyramid

        for slot in shown.indices {
            guard let old = shown[slot], now - old.time > Self.maximumAge else { continue }
            shown[slot] = nil
            buffer.addCompletedHandler { [weak self] _ in self?.lock.withLock { self?.recycle(old) } }
        }
        let captures = ([pending] + shown).compactMap { $0 }
        for capture in captures {
            run(buffer, table[.track]!, [pyramid, capture.pyramid, moved, capture.track, capture.spareTrack], gridWidth, gridHeight) { $0.setBuffer(statistics, offset: 0, index: 0) }
            swap(&capture.track, &capture.spareTrack)
            capture.isStill = false
        }

        let fresh = shown.map { $0.map { Float(1 - Self.ramp((now - $0.time - 0.7) / (Self.maximumAge - 0.7))) } ?? 0 }
        let isShown = shown.contains { $0 != nil }
        let target = !isShown || governor.isPaused ? 0.0 : 1.0
        level += min(max(target - level, -step / 0.3), step / 0.3)
        let still = 0.015 + 0.2 * settings.stability
        frame.blend = SIMD4(0, Float(1 - exp(-step / still)), gathered == nil ? 0 : 1, 0)
        frame.control = SIMD4(Float(settings.strength * level), 0, 0, 0)

        let empty = emptyTexture()
        let next = texture("gathered", width / 2, height / 2)
        for current in shown.compactMap({ $0 }) {
            var region = [current.region, SIMD4<Float>(0.14, current.hasPick ? 1 : 0, 0.3, governor.period < 0.011 ? 2 : 3)]
            run(buffer, table[.select]!, [luma.texture, chroma.texture, current.track, current.colorView.texture, moved,
                                          current.pick, current.sparePick], next.width, next.height) {
                bytes($0)
                $0.setBytes(&region, length: 32, index: 1)
            }
            swap(&current.pick, &current.sparePick)
            current.hasPick = true
        }
        let old = gathered
        var layers = shown.map { $0?.region ?? CharacterFinder.whole } + [SIMD4(fresh[0], fresh[1], fresh[2], 0)]
        run(buffer, table[.gather]!, shown.map { $0?.residual ?? empty } + shown.map { $0?.pick ?? empty } + [moved, old ?? empty, next],
            next.width, next.height) {
            bytes($0)
            $0.setBytes(&layers, length: 64, index: 1)
            $0.setBuffer(statistics, offset: 0, index: 2)
        }
        gathered = next
        run(buffer, table[.apply]!, [
            luma.texture, chroma.texture, next, outLuma.texture, outChroma.texture,
        ], chroma.texture.width, chroma.texture.height, bytes)

        var launch: Capture?
        if engine != nil, !inferring, governor.mayStart(at: now) {
            launch = capture(buffer, table, luma.texture, chroma.texture, pyramid, at: now, bytes)
        }
        let look = frames % 12 == 0 ? smallPicture(buffer, table, luma.texture, chroma.texture, bytes) : nil
        let finder = finder
        let scratch = before
        buffer.addCompletedHandler { [weak self] _ in
            if let look { finder.scan(look.buffer) }
            self?.lock.withLock { for texture in [scratch, old] { if let texture { self?.recycle(texture) } } }
        }
        return Encoded(keep: [luma, chroma, outLuma, outChroma, source, captures, look as Any], launch: launch,
                       statistics: statistics, enhanced: isShown && level > 0)
    }
    // End: GPU work

    // MARK: - Network input
    // Captures the picture that the network looks at. Links: CharacterFinder.swift, CscRows.swift,
    // MetalVideoPresenter.swift.
    private func capture(_ buffer: MTLCommandBuffer, _ table: [Kernel: MTLComputePipelineState], _ luma: MTLTexture,
                         _ chroma: MTLTexture, _ pyramid: MTLTexture, at now: Double,
                         _ bytes: @escaping (MTLComputeCommandEncoder) -> Void) -> Capture? {
        let plan = governor.plan, sight = finder.latest
        var places: [SIMD4<Float>?] = [CharacterFinder.whole] + sight.people
        if governor.period < 0.011 {
            let only = sight.people.firstIndex { $0 != nil }.map { $0 + 1 } ?? 0
            for slot in places.indices where slot != only { places[slot] = nil }
        }
        func wait(_ slot: Int) -> Double {
            (now - (shown[slot]?.time ?? now - 10)) * (slot == 0 && sight.found ? 0.25 : 1)
        }
        let slot = places.indices.filter { places[$0] != nil }.max { wait($0) < wait($1) } ?? 0
        let current = shown[slot]
        guard let color = pooled(plan.width, plan.height, kCVPixelFormatType_64RGBAHalf, .rgba16Float), let motion
        else { return nil }
        let own = texture("pyramid", pyramid.width, pyramid.height, format: .r16Float, mips: 5)
        if let blit = buffer.makeBlitCommandEncoder() {
            blit.copy(from: pyramid, to: own)
            blit.endEncoding()
        }
        let new = Capture(
            color: color, region: places[slot]!, pyramid: own,
            track: texture("grid", motion.width, motion.height), spareTrack: texture("grid", motion.width, motion.height),
            pick: texture("pick", luma.width / 2, luma.height / 2), sparePick: texture("pick", luma.width / 2, luma.height / 2),
            time: now)
        new.slot = slot
        var region = new.region
        run(buffer, table[.capture]!, [luma, chroma, color.texture], plan.width, plan.height) {
            bytes($0)
            $0.setBytes(&region, length: 16, index: 1)
        }
        run(buffer, table[.still]!, [new.track], motion.width, motion.height)
        if let current, !needsReset {
            let history = texture("grid", motion.width, motion.height)
            if let blit = buffer.makeBlitCommandEncoder() {
                blit.copy(from: current.track, to: history)
                blit.endEncoding()
            }
            new.historyTrack = history
        }
        pending = new
        inferring = true
        return new
    }

    private func smallPicture(_ buffer: MTLCommandBuffer, _ table: [Kernel: MTLComputePipelineState], _ luma: MTLTexture,
                              _ chroma: MTLTexture, _ bytes: @escaping (MTLComputeCommandEncoder) -> Void) -> Plane? {
        guard let small = pooled(640, 360, kCVPixelFormatType_32BGRA, .bgra8Unorm) else { return nil }
        var region = CharacterFinder.whole
        run(buffer, table[.capture]!, [luma, chroma, small.texture], 640, 360) {
            bytes($0)
            $0.setBytes(&region, length: 16, index: 1)
        }
        return small
    }

    private func prepare(_ source: CVPixelBuffer, isHDR: Bool) -> Bool {
        let wanted = Sizes(width: CVPixelBufferGetWidth(source), height: CVPixelBufferGetHeight(source),
                           format: CVPixelBufferGetPixelFormatType(source), hdr: isHDR)
        if wanted == sizes { return motion != nil && kernels != nil }
        sizes = wanted
        pending = nil; shown = [nil, nil, nil]; gathered = nil
        lastPyramid = nil
        needsReset = true
        spares = [:]
        pools = [:]
        motion = nil
        guard CVPixelBufferGetPlaneCount(source) == 2, wanted.width >= 640, wanted.height >= 360 else { return false }
        let needed = Flags(hdr: isHDR, fullChroma: CVPixelBufferGetWidthOfPlane(source, 1) == wanted.width,
                           wide: MetalVideoPresenter.tenBitBuffer(source))
        if needed != flags {
            flags = needed
            kernels = nil
            loader.async { [weak self, device, library] in
                let made = Kernels(device: device, library: library, flags: needed)
                self?.lock.withLock { if self?.flags == needed { self?.kernels = made } }
            }
        }
        let gridWidth = (wanted.width + 15) / 16, gridHeight = (wanted.height + 15) / 16
        motion = texture("grid", gridWidth, gridHeight)
        spareMotion = texture("grid", gridWidth, gridHeight)
        rawMotion = texture("grid", gridWidth, gridHeight)
        return kernels != nil
    }

    private func uniform(_ source: CVPixelBuffer, wide: Bool) -> FrameUniform {
        let rows = CscRows.rows(CscRows.signal(of: source), depth: wide ? 10 : 8, msbPacked: wide)
        func part(_ row: SIMD4<Float>) -> SIMD3<Float> { SIMD3(row.x, row.y, row.z) }
        let back = simd_float3x3(rows: [part(rows.r0), part(rows.r1), part(rows.r2)]).inverse.transpose
        var frame = FrameUniform()
        frame.r0 = rows.r0; frame.r1 = rows.r1; frame.r2 = rows.r2
        frame.y0 = SIMD4(back.columns.0, 0); frame.y1 = SIMD4(back.columns.1, 0); frame.y2 = SIMD4(back.columns.2, 0)
        frame.size = SIMD4(Float(sizes.width), Float(sizes.height), 0, 0)
        return frame
    }
    // End: Network input

    // MARK: - Buffers
    // Small helpers for textures and buffers.
    static func ramp(_ value: Double) -> Double {
        let t = min(max(value, 0), 1)
        return t * t * (3 - 2 * t)
    }

    private func run(_ buffer: MTLCommandBuffer, _ state: MTLComputePipelineState, _ textures: [MTLTexture],
                     _ width: Int, _ height: Int, _ bind: ((MTLComputeCommandEncoder) -> Void)? = nil) {
        guard let encoder = buffer.makeComputeCommandEncoder() else { return }
        encoder.setComputePipelineState(state)
        encoder.setTextures(textures, range: 0..<textures.count)
        bind?(encoder)
        let across = state.threadExecutionWidth
        encoder.dispatchThreads(MTLSize(width: width, height: height, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: across, height: max(1, min(8, state.maxTotalThreadsPerThreadgroup / across)), depth: 1))
        encoder.endEncoding()
    }

    private func texture(_ kind: String, _ width: Int, _ height: Int, format: MTLPixelFormat = .rgba16Float, mips: Int = 1) -> MTLTexture {
        let key = "\(width)x\(height)-\(format.rawValue)-\(mips)"
        if let spare = spares[key]?.popLast() { return spare }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: width, height: height, mipmapped: mips > 1)
        descriptor.mipmapLevelCount = mips
        descriptor.usage = [.shaderRead, .shaderWrite, .renderTarget]
        descriptor.storageMode = .private
        let made = device.makeTexture(descriptor: descriptor)!
        made.label = kind
        return made
    }

    private func recycle(_ texture: MTLTexture) {
        let key = "\(texture.width)x\(texture.height)-\(texture.pixelFormat.rawValue)-\(texture.mipmapLevelCount)"
        if spares[key, default: []].count < 6 { spares[key, default: []].append(texture) }
    }

    private func emptyTexture() -> MTLTexture {
        if let blank { return blank }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: 1, height: 1, mipmapped: false)
        descriptor.storageMode = .shared
        let made = device.makeTexture(descriptor: descriptor)!
        var zero = SIMD4<UInt16>(repeating: 0)
        made.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &zero, bytesPerRow: 8)
        blank = made
        return made
    }

    private func pooled(_ width: Int, _ height: Int, _ format: OSType, _ metal: MTLPixelFormat) -> Plane? {
        buffer(width, height, format).flatMap { plane($0, 0, metal) }
    }

    private func output(for source: CVPixelBuffer) -> CVPixelBuffer? {
        guard let made = buffer(sizes.width, sizes.height, sizes.format) else { return nil }
        CVBufferPropagateAttachments(source, made)
        return made
    }

    private func buffer(_ width: Int, _ height: Int, _ format: OSType) -> CVPixelBuffer? {
        let key = "\(width)x\(height)-\(format)"
        if pools[key] == nil {
            var pool: CVPixelBufferPool?
            CVPixelBufferPoolCreate(nil, nil, [
                kCVPixelBufferWidthKey: width, kCVPixelBufferHeightKey: height, kCVPixelBufferPixelFormatTypeKey: format,
                kCVPixelBufferMetalCompatibilityKey: true, kCVPixelBufferIOSurfacePropertiesKey: [:] as [CFString: Any],
            ] as CFDictionary, &pool)
            pools[key] = pool
        }
        var made: CVPixelBuffer?
        if let pool = pools[key] { CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made) }
        return made
    }

    private func plane(_ buffer: CVPixelBuffer, _ index: Int, _ format: MTLPixelFormat) -> Plane? {
        let planar = CVPixelBufferIsPlanar(buffer)
        let width = planar ? CVPixelBufferGetWidthOfPlane(buffer, index) : CVPixelBufferGetWidth(buffer)
        let height = planar ? CVPixelBufferGetHeightOfPlane(buffer, index) : CVPixelBufferGetHeight(buffer)
        let usage = [kCVMetalTextureUsage: MTLTextureUsage([.shaderRead, .shaderWrite]).rawValue] as CFDictionary
        var made: CVMetalTexture?
        CVMetalTextureCacheCreateTextureFromImage(nil, cache, buffer, usage, format, width, height, index, &made)
        guard let made, CVMetalTextureGetTexture(made) != nil else { return nil }
        return Plane(buffer: buffer, holder: made)
    }
    // End: Buffers
}
// End: NeuralStage
#endif
