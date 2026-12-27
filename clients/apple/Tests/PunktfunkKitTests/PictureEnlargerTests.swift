#if os(macOS)
import CoreGraphics
import Metal
import MetalFX
import XCTest
@testable import PunktfunkKit

final class PictureEnlargerTests: XCTestCase {
    private func picture(_ w: Int, _ h: Int) throws -> CGImage {
        let c = try XCTUnwrap(CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        for (color, rect) in [
            (CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1), CGRect(x: 0, y: 0, width: w / 2, height: h)),
            (CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1), CGRect(x: w / 2, y: 0, width: w - w / 2, height: h)),
            (CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1), CGRect(x: 0, y: h * 3 / 4, width: w, height: h)),
        ] { c.setFillColor(color); c.fill(rect) }
        return try XCTUnwrap(c.makeImage())
    }

    func testASmallPictureGrowsWithItsShapeAndColours() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        try XCTSkipUnless(MTLFXSpatialScalerDescriptor.supportsDevice(device), "no MetalFX")
        let big = try XCTUnwrap(PictureEnlarger.enlarge(try picture(320, 180), longSide: 3840))
        XCTAssertEqual([big.width, big.height], [3840, 2160])
        let bytes = try XCTUnwrap(big.dataProvider?.data as Data?)
        func pixel(_ x: Int, _ y: Int) -> [Int] {
            (0..<3).map { Int(bytes[y * big.bytesPerRow + x * 4 + $0]) }
        }
        for (at, want) in [((900, 1400), [255, 0, 0]), ((2900, 1400), [0, 0, 255]), ((1900, 200), [0, 255, 0])] {
            for (got, wanted) in zip(pixel(at.0, at.1), want) { XCTAssertEqual(got, wanted, accuracy: 6) }
        }
    }

    func testALargePictureIsLeftAlone() throws {
        XCTAssertNil(PictureEnlarger.enlarge(try picture(400, 200), longSide: 400))
    }
}
#endif
