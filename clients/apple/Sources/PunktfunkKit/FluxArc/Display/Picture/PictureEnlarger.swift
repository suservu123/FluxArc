#if os(macOS)
import CoreGraphics
import Metal
import MetalFX

// MARK: - PictureEnlarger
// Upscales still pictures such as game covers.
public enum PictureEnlarger {
    public static func enlarge(_ picture: CGImage, longSide: Int) -> CGImage? {
        let (w, h) = (picture.width, picture.height)
        let factor = Double(longSide) / Double(max(w, h))
        guard factor > 1, let device = MTLCreateSystemDefaultDevice(),
              MTLFXSpatialScalerDescriptor.supportsDevice(device) else { return nil }
        let size = (w: Int((Double(w) * factor).rounded()), h: Int((Double(h) * factor).rounded()))

        let plan = MTLFXSpatialScalerDescriptor()
        (plan.inputWidth, plan.inputHeight) = (w, h)
        (plan.outputWidth, plan.outputHeight) = (size.w, size.h)
        plan.colorTextureFormat = .rgba8Unorm
        plan.outputTextureFormat = .rgba8Unorm
        plan.colorProcessingMode = .perceptual

        func texture(_ w: Int, _ h: Int, _ usage: MTLTextureUsage, _ storage: MTLStorageMode) -> MTLTexture? {
            let d = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .rgba8Unorm, width: w, height: h, mipmapped: false)
            (d.usage, d.storageMode) = (usage, storage)
            return device.makeTexture(descriptor: d)
        }
        guard let scaler = plan.makeSpatialScaler(device: device),
              let source = canvas(w, h), let result = canvas(size.w, size.h),
              let pixels = source.data, let out = result.data,
              let input = texture(w, h, scaler.colorTextureUsage, .shared),
              let scaled = texture(size.w, size.h, scaler.outputTextureUsage, .private),
              let readable = texture(size.w, size.h, .shaderRead, .shared),
              let commands = device.makeCommandQueue()?.makeCommandBuffer() else { return nil }

        source.draw(picture, in: CGRect(x: 0, y: 0, width: w, height: h))
        input.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0,
                      withBytes: pixels, bytesPerRow: source.bytesPerRow)
        scaler.colorTexture = input
        scaler.outputTexture = scaled
        scaler.encode(commandBuffer: commands)
        guard let copy = commands.makeBlitCommandEncoder() else { return nil }
        copy.copy(from: scaled, to: readable)
        copy.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        guard commands.status == .completed else { return nil }
        readable.getBytes(out, bytesPerRow: result.bytesPerRow,
                          from: MTLRegionMake2D(0, 0, size.w, size.h), mipmapLevel: 0)
        return result.makeImage()
    }

    private static func canvas(_ w: Int, _ h: Int) -> CGContext? {
        CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    }
}
// End: PictureEnlarger
#endif
