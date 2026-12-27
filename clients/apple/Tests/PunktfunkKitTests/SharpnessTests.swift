#if os(macOS)
import Metal
import XCTest
@testable import PunktfunkKit

final class SharpnessTests: XCTestCase {
    func testOffUntilPicked() throws {
        let name = "SharpnessTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertEqual(Upscaler.storedSharpness(defaults), 0)
        defaults.set(0.5, forKey: Upscaler.sharpnessKey)
        XCTAssertEqual(Upscaler.storedSharpness(defaults), 0.5)
    }

    func testStrengthFollowsTheSlider() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let state = try XCTUnwrap(MetalVideoPresenter.pipelines?.sharpen[.bgra8Unorm])
        let queue = try XCTUnwrap(device.makeCommandQueue())
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 8, height: 8, mipmapped: false)
        d.storageMode = .shared
        d.usage = [.shaderRead, .renderTarget]
        let source = try XCTUnwrap(device.makeTexture(descriptor: d)), target = try XCTUnwrap(device.makeTexture(descriptor: d))
        let edge = (0..<64).flatMap { i -> [UInt8] in let v: UInt8 = i % 8 < 4 ? 90 : 160; return [v, v, v, 255] }
        let all = MTLRegionMake2D(0, 0, 8, 8)
        source.replace(region: all, mipmapLevel: 0, withBytes: edge, bytesPerRow: 32)
        func overshoot(_ amount: Float) throws -> Int {
            let buffer = try XCTUnwrap(queue.makeCommandBuffer())
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = target
            pass.colorAttachments[0].storeAction = .store
            let draw = try XCTUnwrap(buffer.makeRenderCommandEncoder(descriptor: pass))
            draw.setRenderPipelineState(state)
            draw.setFragmentTexture(source, index: 0)
            var uniforms = (amount, UInt32(0))
            draw.setFragmentBytes(&uniforms, length: MemoryLayout.size(ofValue: uniforms), index: 0)
            draw.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            draw.endEncoding()
            buffer.commit()
            buffer.waitUntilCompleted()
            var pixels = [UInt8](repeating: 0, count: 256)
            target.getBytes(&pixels, bytesPerRow: 32, from: all, mipmapLevel: 0)
            return Int(pixels[4 * (4 * 8 + 4)]) - 160
        }
        let low = try overshoot(0.05), half = try overshoot(0.5), full = try overshoot(1)
        XCTAssertLessThanOrEqual(low, 3)
        XCTAssertGreaterThan(half, low * 2)
        XCTAssertGreaterThan(full, half * 3 / 2)
    }
}
#endif
