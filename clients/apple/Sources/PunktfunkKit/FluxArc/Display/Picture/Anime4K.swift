#if os(macOS)
import Foundation
import Metal

// MARK: - Anime4K
// Anime4K upscaler on the GPU.
final class Anime4K {
    struct Frame: Equatable {
        let iw, ih, ow, oh: Int
        let format: MTLPixelFormat
        let separateOutput: Bool
    }

    final class Textures {
        fileprivate var frame: Frame?
        fileprivate var layers: [MTLTexture] = []
        private(set) var input: MTLTexture!
        private(set) var output: MTLTexture?

        fileprivate func allocate(_ frame: Frame, layers count: Int, on device: MTLDevice) -> Bool {
            if self.frame == frame { return true }
            self.frame = nil
            func texture(_ format: MTLPixelFormat, _ w: Int, _ h: Int, _ usage: MTLTextureUsage) -> MTLTexture? {
                let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: w, height: h, mipmapped: false)
                d.storageMode = .private
                d.usage = usage
                return device.makeTexture(descriptor: d)
            }
            input = texture(frame.format, frame.iw, frame.ih, [.renderTarget, .shaderRead])
            output = frame.separateOutput
                ? texture(frame.format, frame.ow, frame.oh, [.renderTarget, .shaderRead]) : nil
            layers = (0..<count).compactMap { _ in texture(.rgba16Float, frame.iw, frame.ih, [.shaderRead, .shaderWrite]) }
            guard input != nil, layers.count == count, !frame.separateOutput || output != nil else { return false }
            self.frame = frame
            return true
        }
    }

    let name: String
    let direct = Textures(), parked = Textures()
    private let device: MTLDevice
    private let weights: MTLBuffer
    private let first, middle, last: MTLComputePipelineState
    private let join: [MTLPixelFormat: MTLRenderPipelineState]
    private let layerCount: Int
    private let lastReadsAll: Bool

    init?(device: MTLDevice, light: Bool) {
        let detailed = !light
        let model = detailed ? "M" : "S"
        guard let url = Bundle.module.url(forResource: model, withExtension: "bin", subdirectory: "Anime4K"),
              let data = try? Data(contentsOf: url),
              let weights = data.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count) }),
              let library = try? device.makeLibrary(source: Self.source, options: nil)
        else { return nil }
        func kernel(_ name: String) -> MTLComputePipelineState? {
            library.makeFunction(name: name).flatMap { try? device.makeComputePipelineState(function: $0) }
        }
        guard let first = kernel("a4k_first"), let middle = kernel("a4k_middle"),
              let last = kernel(detailed ? "a4k_last_all" : "a4k_middle") else { return nil }
        var join: [MTLPixelFormat: MTLRenderPipelineState] = [:]
        for format in [MTLPixelFormat.bgra8Unorm, sdr10Drawable, hdrDrawable] {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = library.makeFunction(name: "a4k_vertex")
            d.fragmentFunction = library.makeFunction(name: "a4k_join")
            d.colorAttachments[0].pixelFormat = format
            join[format] = try? device.makeRenderPipelineState(descriptor: d)
        }
        name = "Anime4K-\(model)"
        (self.device, self.weights, self.join) = (device, weights, join)
        (self.first, self.middle, self.last) = (first, middle, last)
        (layerCount, lastReadsAll) = (detailed ? 8 : 4, detailed)
    }

    func prepare(_ textures: Textures, _ frame: Frame) -> Bool {
        join[frame.format] != nil && textures.allocate(frame, layers: layerCount, on: device)
    }

    func encode(_ buffer: MTLCommandBuffer, _ textures: Textures, to target: MTLTexture) -> Bool {
        guard let frame = textures.frame, let state = join[frame.format],
              let compute = buffer.makeComputeCommandEncoder() else { return false }
        let grid = MTLSize(width: frame.iw, height: frame.ih, depth: 1)
        let group = MTLSize(width: 8, height: 8, depth: 1)
        let halfSize = 2, matrix = 16 * halfSize, bias = 4 * halfSize
        var offset = 0
        for (n, output) in textures.layers.enumerated() {
            let isLast = n == layerCount - 1
            compute.setComputePipelineState(n == 0 ? first : isLast ? last : middle)
            if isLast && lastReadsAll {
                compute.setTextures(Array(textures.layers.dropLast()), range: 1..<layerCount)
            } else {
                compute.setTexture(n == 0 ? textures.input : textures.layers[n - 1], index: 1)
            }
            compute.setTexture(output, index: 0)
            compute.setBuffer(weights, offset: offset, index: 0)
            compute.dispatchThreads(grid, threadsPerThreadgroup: group)
            let matrices = n == 0 ? 9 : isLast && lastReadsAll ? 14 : 18
            offset += matrices * matrix + bias
        }
        compute.endEncoding()

        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let draw = buffer.makeRenderCommandEncoder(descriptor: pass) else { return false }
        draw.setRenderPipelineState(state)
        draw.setFragmentTexture(textures.input, index: 0)
        draw.setFragmentTexture(textures.layers.last, index: 1)
        var size = SIMD2(Float(target.width), Float(target.height))
        draw.setFragmentBytes(&size, length: MemoryLayout.size(ofValue: size), index: 0)
        draw.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        draw.endEncoding()
        return true
    }

    private static let source = """
    #include <metal_stdlib>
    using namespace metal;
    constexpr sampler edge(coord::pixel, filter::nearest, address::clamp_to_edge);

    kernel void a4k_first(texture2d<half, access::write> out [[texture(0)]], texture2d<half> in [[texture(1)]],
                          constant half4x4* w [[buffer(0)]], uint2 p [[thread_position_in_grid]]) {
        half4 sum = *(constant half4*)(w + 9);
        for (int n = 0; n < 9; n++)
            sum += w[n] * in.sample(edge, float2(p) + 0.5 + float2(n / 3 - 1, n % 3 - 1));
        out.write(sum, p);
    }

    kernel void a4k_middle(texture2d<half, access::write> out [[texture(0)]], texture2d<half> in [[texture(1)]],
                           constant half4x4* w [[buffer(0)]], uint2 p [[thread_position_in_grid]]) {
        half4 sum = *(constant half4*)(w + 18);
        for (int n = 0; n < 9; n++) {
            half4 v = in.sample(edge, float2(p) + 0.5 + float2(n / 3 - 1, n % 3 - 1));
            sum += w[n] * max(v, 0.0h) + w[n + 9] * max(-v, 0.0h);
        }
        out.write(sum, p);
    }

    kernel void a4k_last_all(texture2d<half, access::write> out [[texture(0)]],
                             array<texture2d<half, access::read>, 7> in [[texture(1)]],
                             constant half4x4* w [[buffer(0)]], uint2 p [[thread_position_in_grid]]) {
        half4 sum = *(constant half4*)(w + 14);
        for (int n = 0; n < 7; n++) {
            half4 v = in[n].read(p);
            sum += w[n * 2] * max(v, 0.0h) + w[n * 2 + 1] * max(-v, 0.0h);
        }
        out.write(sum, p);
    }

    vertex float4 a4k_vertex(uint id [[vertex_id]]) {
        return float4(float((id << 1) & 2) * 2.0 - 1.0, float(id & 2) * 2.0 - 1.0, 0, 1);
    }

    static float detail(texture2d<float, access::read> d, int2 q) {
        q = clamp(q, int2(0), int2(d.get_width(), d.get_height()) * 2 - 1);
        return d.read(uint2(q / 2))[(q.y & 1) * 2 + (q.x & 1)];
    }

    fragment float4 a4k_join(float4 pos [[position]], texture2d<float> picture [[texture(0)]],
                             texture2d<float, access::read> details [[texture(1)]], constant float2& size [[buffer(0)]]) {
        constexpr sampler smooth(filter::linear, address::clamp_to_edge);
        float2 uv = pos.xy / size;
        float2 at = uv * float2(details.get_width(), details.get_height()) * 2.0 - 0.5;
        int2 q = int2(floor(at));
        float2 f = at - float2(q);
        float extra = mix(mix(detail(details, q), detail(details, q + int2(1, 0)), f.x),
                          mix(detail(details, q + int2(0, 1)), detail(details, q + int2(1, 1)), f.x), f.y);
        return float4(saturate(picture.sample(smooth, uv).rgb + extra), 1.0);
    }
    """
}
// End: Anime4K
#endif
