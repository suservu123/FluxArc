#if os(macOS)
import XCTest
import CoreVideo
import MetalFX
import os
import QuartzCore
@testable import PunktfunkKit

final class MetalFXHDRTests: XCTestCase {
    private func presenter() throws -> MetalVideoPresenter {
        guard let device = MTLCreateSystemDefaultDevice(),
              MTLFXSpatialScalerDescriptor.supportsDevice(device) else { throw XCTSkip("No MetalFX") }
        let p = try XCTUnwrap(MetalVideoPresenter.make())
        p.configureScale(.balanced)
        p.sharpness = 0 // these compare MetalFX output exactly; SharpenTests covers the sharpen pass
        return p
    }

    private func source() throws -> CVPixelBuffer {
        var buffer: CVPixelBuffer?
        let attrs: [CFString: Any] = [kCVPixelBufferMetalCompatibilityKey: true,
                                      kCVPixelBufferIOSurfacePropertiesKey: [:] as [String: Any]]
        XCTAssertEqual(CVPixelBufferCreate(nil, 2032, 1314, kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange,
                                           attrs as CFDictionary, &buffer), kCVReturnSuccess)
        let pb = try XCTUnwrap(buffer)
        CVBufferSetAttachment(pb, kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_2020, .shouldPropagate)
        CVPixelBufferLockBaseAddress(pb, [])
        defer { CVPixelBufferUnlockBaseAddress(pb, []) }
        for plane in 0...1 {
            let base = try XCTUnwrap(CVPixelBufferGetBaseAddressOfPlane(pb, plane))
            for y in 0..<CVPixelBufferGetHeightOfPlane(pb, plane) {
                let row = base.advanced(by: y * CVPixelBufferGetBytesPerRowOfPlane(pb, plane))
                    .assumingMemoryBound(to: UInt16.self)
                if plane == 1 { row.initialize(repeating: 512 << 6, count: 2032) }
                else {
                    for (n, code) in [64, 283, 502, 721].enumerated() {
                        row.advanced(by: n * 508).initialize(repeating: UInt16(code << 6), count: 508)
                    }
                }
            }
        }
        return pb
    }

    func testBalancedHDRRoundTripAndFormatChanges() throws {
        guard hdrDrawable == .bgr10a2Unorm, HdrMode.current == .pq else { throw XCTSkip("PQ output only") }
        let p = try presenter(), pb = try source()
        let size = CGSize(width: 3456, height: 2234)
        p.layer.drawableSize = size
        p.setDrawableTarget(size)
        for hdr in [false, true, true, false] {
            try autoreleasepool {
                p.configure(hdr: hdr, tenBitSDR: true)
                let d = try XCTUnwrap(p.layer.nextDrawable())
                let done = expectation(description: "GPU finished")
                p.onGPUTime = { start, end in
                    print("GPU ms", (end - start) * 1000)
                    done.fulfill()
                }
                XCTAssertTrue(p.render(pb, isHDR: hdr, into: d))
                wait(for: [done], timeout: 5)
                XCTAssertEqual(p.scaleStatus.algorithm, "MetalFX", p.scaleStatus.reason ?? "")
                XCTAssertEqual(p.scaleStatus.hdr, hdr)
                XCTAssertEqual(p.scaleStatus.ow, 3456)
                XCTAssertEqual(p.scaleStatus.iw, 2032)
                let device = d.texture.device
                let dst = try XCTUnwrap(device.makeBuffer(length: 1024, options: .storageModeShared))
                let cmd = try XCTUnwrap(device.makeCommandQueue()?.makeCommandBuffer())
                let blit = try XCTUnwrap(cmd.makeBlitCommandEncoder())
                for x in 0..<4 {
                    blit.copy(from: d.texture, sourceSlice: 0, sourceLevel: 0,
                              sourceOrigin: MTLOrigin(x: 432 + 864*x, y: 1117, z: 0),
                              sourceSize: MTLSize(width: 1, height: 1, depth: 1),
                              to: dst, destinationOffset: x*256, destinationBytesPerRow: 256,
                              destinationBytesPerImage: 256)
                }
                blit.endEncoding()
                cmd.commit()
                cmd.waitUntilCompleted()
                XCTAssertEqual(cmd.status, .completed)
                let pixels = (0..<4).map { dst.contents().load(fromByteOffset: 256 * $0, as: UInt32.self) }
                print("PQ codes", pixels.map { $0 & 1023 })
                for (i, pixel) in pixels.enumerated() {
                    for shift in [0, 10, 20] {
                        XCTAssertEqual(Double((pixel >> shift) & 1023), Double(i)*1023/4, accuracy: 6)
                    }
                }
            }
        }
    }

    func testHDRLateLatch() throws {
        let p = try presenter(), pb = try source()
        let size = CGSize(width: 3456, height: 2234)
        p.layer.drawableSize = size
        p.setDrawableTarget(size)
        p.configure(hdr: true)
        let first = try XCTUnwrap(p.layer.nextDrawable())
        XCTAssertTrue(p.render(pb, isHDR: true, into: first))
        let next = try XCTUnwrap(p.layer.nextDrawable())
        guard let pass = p.park(next) else { throw XCTSkip("Late latch unsupported") }
        let done = expectation(description: "latched HDR frame")
        p.onGPUTime = { _, _ in done.fulfill() }
        XCTAssertTrue(p.latch(pass, pb, isHDR: true, onPresented: nil))
        wait(for: [done], timeout: 5)
        XCTAssertEqual(p.scaleStatus.algorithm, "MetalFX")
        XCTAssertTrue(p.scaleStatus.hdr)
        var window = GPUWindow()
        window.record(0.003, status: p.scaleStatus)
        XCTAssertTrue(window.summary().contains("MetalFX 1/1 HDR · 2032×1314 → 3456×2234"))
        XCTAssertNil(window.warning())
    }

    func testBalancedHDROffscreenCost() throws {
        let p = try presenter(), pb = try source()
        let size = CGSize(width: 3456, height: 2234)
        p.layer.drawableSize = size
        p.setDrawableTarget(size)
        p.configure(hdr: true)
        let times = OSAllocatedUnfairLock(initialState: [Double]())
        let done = DispatchSemaphore(value: 0)
        p.onGPUTime = { start, end in
            times.withLock { $0.append((end - start) * 1000) }
            done.signal()
        }
        for _ in 0..<132 {
            try autoreleasepool {
                let drawable = try XCTUnwrap(p.layer.nextDrawable())
                XCTAssertTrue(p.render(pb, isHDR: true, into: drawable))
                XCTAssertEqual(done.wait(timeout: .now() + 3), .success)
                XCTAssertEqual(p.scaleStatus.algorithm, "MetalFX")
            }
        }
        let samples = times.withLock { $0.dropFirst(12).sorted() }
        XCTAssertEqual(samples.count, 120)
        if samples.count == 120 {
            print("MetalFX HDR GPU ms p50", samples[59], "p95", samples[113],
                  "over 8.33ms", samples.filter { $0 > 1000.0 / 120 }.count)
        }
    }

    func testBypassAndWindow() throws {
        let p = try presenter(), pb = try source()
        let size = CGSize(width: 2032, height: 1314)
        p.layer.drawableSize = size
        p.setDrawableTarget(size)
        p.configure(hdr: true)
        XCTAssertTrue(p.render(pb, isHDR: true))
        var window = GPUWindow()
        window.record(0.002, status: p.scaleStatus)
        XCTAssertTrue(window.summary().contains("Native HDR"))
        XCTAssertTrue(window.summary().contains("GPU 2.00 ms"))
        XCTAssertTrue(window.warning()?.contains("1.2×") == true)
    }
}
#endif
