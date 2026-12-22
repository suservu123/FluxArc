#if os(macOS)
import XCTest
import AVFoundation
import AppKit
@testable import PunktfunkKit

final class MacPlaybackTests: XCTestCase {
    @MainActor
    func testScreenHDRCapability() {
        XCTAssertFalse(NativeDisplay.supportsHDR(on: nil))
        for screen in NSScreen.screens {
            XCTAssertEqual(NativeDisplay.supportsHDR(on: screen),
                           screen.maximumPotentialExtendedDynamicRangeColorComponentValue > 1)
        }
    }

    func testPQWhite() {
        for value: Double? in [nil, .nan, .infinity, 0, 401] {
            XCTAssertEqual(MetalVideoPresenter.calibratedWhite(value), 203)
        }
        for value: Double in [100, 203, 300, 400] {
            XCTAssertEqual(MetalVideoPresenter.calibratedWhite(value), Float(value))
        }
    }

    func testHeadphoneGraph() throws {
        for channels in [2, 6, 8] {
            let engine = AVAudioEngine()
            let output = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 2))
            let format = channels == 2 ? output : AVAudioFormat(standardFormatWithSampleRate: 48000,
                channelLayout: try XCTUnwrap(wireChannelLayout(channels: channels)))
            let source = AVAudioSourceNode(format: format) { _, _, count, abl in
                for (i, buffer) in UnsafeMutableAudioBufferListPointer(abl).enumerated() {
                    let data = buffer.mData!.assumingMemoryBound(to: Float.self)
                    for j in 0..<Int(count) { data[j] = i == 0 && j % 48 == 0 ? 0.2 : 0 }
                }
                return noErr
            }
            try engine.enableManualRenderingMode(.offline, format: output, maximumFrameCount: 512)
            engine.attach(source)
            XCTAssertFalse(MacSpatial.connect(source, format: format, engine: engine, outputChannels: 6))
            XCTAssertTrue(MacSpatial.connect(source, format: format, engine: engine, outputChannels: 2))
            try engine.start()
            let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: output, frameCapacity: 512))
            var energy = [Float](repeating: 0, count: 2)
            for _ in 0..<8 {
                XCTAssertEqual(try engine.renderOffline(512, to: buffer), .success)
                for i in 0..<2 {
                    for j in 0..<Int(buffer.frameLength) { energy[i] += abs(buffer.floatChannelData![i][j]) }
                }
            }
            engine.stop()
            XCTAssertGreaterThan(energy[0], 0)
            XCTAssertGreaterThan(energy[1], 0)
            XCTAssertGreaterThan(energy[0], energy[1])
        }
    }
}
#endif
