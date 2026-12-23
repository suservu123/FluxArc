import AVFoundation
import XCTest
@testable import PunktfunkKit

final class PadAudioTests: XCTestCase {
    func testSpeakerFeedsTheFirstPairAndHapticsTheSecond() {
        var mixer = PadMixer()
        var channels = (0..<4).map { _ in UnsafeMutablePointer<Float>.allocate(capacity: 480) }
        defer { channels.forEach { $0.deallocate() } }
        func render() -> [Float] {
            channels.forEach { $0.initialize(repeating: 0, count: 480) }
            mixer.render(channels, frames: 480, gain: [0.5, 1])
            return channels.map { $0[0] }
        }
        mixer.push(kind: 1, [Float](repeating: 0.2, count: 960))
        XCTAssertEqual(render(), [0, 0, 0, 0], "held until the prefill is in")
        mixer.push(kind: 1, [Float](repeating: 0.2, count: 960))
        mixer.push(kind: 0, [Float](repeating: 0.8, count: 1920))
        XCTAssertEqual(render(), [0.2, 0.2, 0.4, 0.4])
    }

    func testDecodesTheHostsTenMillisecondStereoOpus() throws {
        let pcm = try XCTUnwrap(AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 48_000, channels: 2, interleaved: true))
        let opus = try XCTUnwrap(opusFormat(framesPerPacket: 480, channels: 2))
        let encoder = try XCTUnwrap(AVAudioConverter(from: pcm, to: opus))
        let tone = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: pcm, frameCapacity: 4800))
        tone.frameLength = 4800
        for i in 0..<9600 { tone.floatChannelData![0][i] = sin(Float(i / 2) * 0.06) * 0.5 }
        let packets = AVAudioCompressedBuffer(format: opus, packetCapacity: 16, maximumPacketSize: 4000)
        var given = false
        var error: NSError?
        encoder.convert(to: packets, error: &error) { _, status in
            if given { status.pointee = .noDataNow; return nil }
            given = true
            status.pointee = .haveData
            return tone
        }
        XCTAssertNil(error)
        let decoder = try XCTUnwrap(PadOpusDecoder(framesPerPacket: 480))
        var loudest: Float = 0
        for n in 0..<Int(packets.packetCount) {
            let d = packets.packetDescriptions![n]
            let bytes = UnsafeRawBufferPointer(start: packets.data + Int(d.mStartOffset), count: Int(d.mDataByteSize))
            loudest = max(loudest, decoder.decode(Array(bytes)).map(abs).max() ?? 0)
        }
        XCTAssertGreaterThan(loudest, 0.2)
    }
}
