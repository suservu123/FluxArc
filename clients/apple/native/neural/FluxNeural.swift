import CoreVideo
import DLSSCore
import DLSSMLX
import Foundation
import MLX

public typealias FluxNeuralDone = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Double) -> Void

private struct Work: @unchecked Sendable {
    let color: CVPixelBuffer
    let context: UnsafeMutableRawPointer?
    let done: FluxNeuralDone
}

private final class Network: @unchecked Sendable {
    static let look = NeuralRenderingFeatureControls(
        normalizedStyle: 1.0 / 128, localToneStrength: 2, localStructureStrength: 2)
    let model: MLXNeuralRenderingDeviceTemporalBackend
    private var writer: MLXPixelBufferWriter?
    private var options: MLXVideoOutputOptions?
    private var index: UInt64 = 0
    private var stream: UInt64 = 1

    init(path: String) throws {
        model = try MLXNeuralRenderingDeviceTemporalBackend(
            packageURL: URL(fileURLWithPath: path), executionMode: .metalFused, computePrecision: .float16)
    }

    func warm(width: Int, height: Int) async {
        guard let options = try? MLXVideoOutputOptions(width: width, height: height),
              let frame = try? MLXVideoFrame(rgb: Data(count: width * height * 12), width: width, height: height)
        else { return }
        for _ in 0..<3 {
            index += 1
            stream += 1
            _ = try? await model.renderVideoFrame(
                frame, motion: nil, context: NeuralRenderFrameContext(streamID: stream, frameIndex: index), outputOptions: options,
                featureControls: Self.look)
        }
        stream += 1
    }

    func run(_ work: Work) async {
        let started = ContinuousClock.now
        do {
            let output = try await infer(work)
            let spent = ContinuousClock.now - started
            let seconds = Double(spent.components.seconds) + Double(spent.components.attoseconds) / 1e18
            work.done(work.context, Unmanaged.passRetained(output).toOpaque(), seconds)
        } catch {
            NSLog("FluxNeural: inference error: %@", String(describing: error))
            work.done(work.context, nil, 0)
        }
    }

    private func infer(_ work: Work) async throws -> CVPixelBuffer {
        let frame = try MLXVideoFrame(pixelBuffer: MLXPixelBuffer(work.color))
        if options?.width != frame.width || options?.height != frame.height {
            options = try MLXVideoOutputOptions(width: frame.width, height: frame.height)
            writer = try MLXPixelBufferWriter(width: frame.width, height: frame.height, halfOutput: true)
        }
        stream += 1
        index += 1
        let result = try await model.renderVideoFrame(
            frame, motion: nil, context: NeuralRenderFrameContext(streamID: stream, frameIndex: index),
            outputOptions: options, featureControls: Self.look)
        return try await writer!.write(result).buffer
    }
}

@_cdecl("flux_neural_create")
public func fluxNeuralCreate(_ path: UnsafePointer<CChar>, _ operations: Int32) -> UnsafeMutableRawPointer? {
    setenv("MLX_MAX_OPS_PER_BUFFER", String(operations), 1)
    Memory.cacheLimit = 96 << 20
    do {
        return Unmanaged.passRetained(try Network(path: String(cString: path))).toOpaque()
    } catch {
        NSLog("FluxNeural: model error: %@", String(describing: error))
        return nil
    }
}

@_cdecl("flux_neural_warm")
public func fluxNeuralWarm(_ handle: UnsafeMutableRawPointer, _ width: Int32, _ height: Int32) {
    let network = Unmanaged<Network>.fromOpaque(handle).takeUnretainedValue()
    let ready = DispatchSemaphore(value: 0)
    Task.detached(priority: .userInitiated) {
        await network.warm(width: Int(width), height: Int(height))
        ready.signal()
    }
    ready.wait()
}

@_cdecl("flux_neural_infer")
public func fluxNeuralInfer(
    _ handle: UnsafeMutableRawPointer, _ color: UnsafeMutableRawPointer, _ context: UnsafeMutableRawPointer?,
    _ done: @escaping FluxNeuralDone
) {
    let network = Unmanaged<Network>.fromOpaque(handle).takeUnretainedValue()
    let work = Work(color: Unmanaged<CVPixelBuffer>.fromOpaque(color).takeUnretainedValue(), context: context, done: done)
    Task.detached(priority: .userInitiated) { await network.run(work) }
}

@_cdecl("flux_neural_memory")
public func fluxNeuralMemory() -> Int64 { Int64(Memory.activeMemory + Memory.cacheMemory) }

@_cdecl("flux_neural_destroy")
public func fluxNeuralDestroy(_ handle: UnsafeMutableRawPointer) {
    Unmanaged<Network>.fromOpaque(handle).release()
    Memory.clearCache()
}
