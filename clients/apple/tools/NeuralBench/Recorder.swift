import AVFoundation
import CoreText
import Metal
import PunktfunkKit
import VideoToolbox

final class Recorder: @unchecked Sendable {
    private static let source = """
    #include <metal_stdlib>
    using namespace metal;
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
    inline float3 rgb(texture2d<float> y, texture2d<float> c, float2 v) {
        float l = (y.sample(s, v).x - 16.0f / 255.0f) * 1.164384f;
        float2 z = c.sample(s, v).xy - 128.0f / 255.0f;
        return saturate(float3(l + 1.792741f * z.y, l - 0.213249f * z.x - 0.532909f * z.y, l + 2.112402f * z.x));
    }
    kernel void pair(texture2d<float> ya [[texture(0)]], texture2d<float> ca [[texture(1)]], texture2d<float> yb [[texture(2)]],
                     texture2d<float> cb [[texture(3)]], texture2d<float, access::write> out [[texture(4)]],
                     constant float4& crop [[buffer(0)]], uint2 p [[thread_position_in_grid]]) {
        uint half_ = out.get_width() / 2;
        bool right = p.x >= half_;
        float2 v = crop.xy + (float2(p.x % half_, p.y) + 0.5f) / float2(half_, out.get_height()) * crop.zw;
        float3 c = right ? rgb(yb, cb, v) : rgb(ya, ca, v);
        out.write(float4(c, 1), p);
    }
    """
    private let device = MTLCreateSystemDefaultDevice()!
    private let queue: MTLCommandQueue
    private let state: MTLComputePipelineState
    private var cache: CVMetalTextureCache!
    private let writer: AVAssetWriter
    private let input: AVAssetWriterInput
    private let adaptor: AVAssetWriterInputPixelBufferAdaptor
    private let work = DispatchQueue(label: "recorder")
    private let hz: Double
    private let width = Int(option("record-width", "1920"))!, height = Int(option("record-height", "1080"))!
    private var crop = SIMD4<Float>(0.25, 0, 0.5, 1)
    private var ai = 0.0, fps = 0.0, label = ""
    private(set) var skipped = 0

    init(path: String, hz: Double) {
        self.hz = hz
        queue = device.makeCommandQueue()!
        let library = try! device.makeLibrary(source: Self.source, options: nil)
        state = try! device.makeComputePipelineState(function: library.makeFunction(name: "pair")!)
        CVMetalTextureCacheCreate(nil, nil, device, nil, &cache)
        let parts = option("crop").split(separator: ",").compactMap { Float($0) }
        if parts.count == 4 { crop = SIMD4(parts[0], parts[1], parts[2], parts[3]) }
        try? FileManager.default.removeItem(atPath: path)
        writer = try! AVAssetWriter(outputURL: URL(fileURLWithPath: path), fileType: .mp4)
        input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                                        AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                                        AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: Int(option("bitrate", "45"))! * 1_000_000, AVVideoExpectedSourceFrameRateKey: hz],
        ])
        input.expectsMediaDataInRealTime = true
        adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height, kCVPixelBufferMetalCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
        ])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
    }

    func stats(ai: Double, label: String) { work.async { self.ai = ai; self.label = label } }
    func shown(fps: Double) { work.async { self.fps = fps } }

    private func plane(_ buffer: CVPixelBuffer, _ index: Int, _ format: MTLPixelFormat, write: Bool = false) -> CVMetalTexture {
        let planar = CVPixelBufferIsPlanar(buffer)
        let w = planar ? CVPixelBufferGetWidthOfPlane(buffer, index) : CVPixelBufferGetWidth(buffer)
        let h = planar ? CVPixelBufferGetHeightOfPlane(buffer, index) : CVPixelBufferGetHeight(buffer)
        var made: CVMetalTexture?
        let usage = write ? [kCVMetalTextureUsage: MTLTextureUsage([.shaderRead, .shaderWrite]).rawValue] as CFDictionary : nil
        CVMetalTextureCacheCreateTextureFromImage(nil, cache, buffer, usage, format, w, h, index, &made)
        return made!
    }

    func add(source: CVPixelBuffer, output: CVPixelBuffer, index: Int) {
        let pair = Box((source, output))
        work.async { [self] in
            guard input.isReadyForMoreMediaData, let pool = adaptor.pixelBufferPool else { skipped += 1; return }
            var made: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made)
            guard let made, let buffer = queue.makeCommandBuffer(), let encoder = buffer.makeComputeCommandEncoder() else { return }
            let views = [plane(pair.value.0, 0, .r8Unorm), plane(pair.value.0, 1, .rg8Unorm), plane(pair.value.1, 0, .r8Unorm),
                         plane(pair.value.1, 1, .rg8Unorm), plane(made, 0, .bgra8Unorm, write: true)]
            encoder.setComputePipelineState(state)
            for (i, view) in views.enumerated() { encoder.setTexture(CVMetalTextureGetTexture(view), index: i) }
            encoder.setBytes(&crop, length: 16, index: 0)
            encoder.dispatchThreads(MTLSize(width: width, height: height, depth: 1), threadsPerThreadgroup: MTLSize(width: 16, height: 16, depth: 1))
            encoder.endEncoding()
            buffer.commit()
            buffer.waitUntilCompleted()
            if option("plain") != "on" { draw(made) }
            adaptor.append(made, withPresentationTime: CMTime(value: CMTimeValue(index), timescale: CMTimeScale(hz)))
        }
    }

    private func draw(_ buffer: CVPixelBuffer) {
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let context = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpace(name: CGColorSpace.itur_709)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return }
        func text(_ value: String, _ x: CGFloat, _ color: CGColor) {
            let size = CGFloat(height) / 42
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: value, attributes: [
                .init(kCTFontAttributeName as String): CTFontCreateWithName("SFMono-Semibold" as CFString, size, nil),
                .init(kCTForegroundColorAttributeName as String): color]))
            let box = CTLineGetBoundsWithOptions(line, [])
            context.setFillColor(CGColor(gray: 0, alpha: 0.62))
            context.fill(CGRect(x: x, y: CGFloat(height) - size * 2.4, width: box.width + size, height: size * 1.7))
            context.textPosition = CGPoint(x: x + size / 2, y: CGFloat(height) - size * 1.85)
            CTLineDraw(line, context)
        }
        text(String(format: "OFF  source %.0f fps", hz), 24, CGColor(gray: 1, alpha: 1))
        text(String(format: "ON  %.0f fps%@  AI %.1f Hz  %@", fps, offscreen ? " (GPU, offline)" : "", ai, label), CGFloat(width / 2) + 24, CGColor(red: 0.45, green: 0.96, blue: 0.84, alpha: 1))
        context.setFillColor(CGColor(gray: 1, alpha: 0.8))
        context.fill(CGRect(x: width / 2 - 1, y: 0, width: 2, height: height))
    }

    func finish() {
        work.sync {}
        input.markAsFinished()
        let wait = DispatchSemaphore(value: 0)
        writer.finishWriting { wait.signal() }
        wait.wait()
        if skipped > 0 { print("recorder skipped", skipped) }
    }
}

struct Box<Value>: @unchecked Sendable {
    let value: Value
    init(_ value: Value) { self.value = value }
}
