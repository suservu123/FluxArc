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

    func testCoilsOverBluetoothAreCutSmallAndSilenceStaysOffTheLink() {
        var stream = CoilStream()
        let loud = [Float](repeating: 0.5, count: 2048)
        let quiet = [Float](repeating: 0, count: 2048)
        XCTAssertEqual(stream.push(quiet, gain: 1), [])
        let chunks = stream.push(loud + loud, gain: 1)
        XCTAssertEqual(chunks.map(\.count), [128, 128])
        XCTAssertEqual(chunks[0][0], 63)
        XCTAssertEqual((0..<6).map { _ in stream.push(quiet, gain: 1).count }, [1, 1, 1, 0, 0, 0])
        let report = HapticDemo.bluetoothReport(chunks[0][...], index: 17, blocks: 2)
        XCTAssertEqual(report.count, 142)
        XCTAssertEqual(report[0], 0x32)
        XCTAssertEqual(report[10], 63)
    }

    func testCoilsAndSpeakerShareAReportUnlessTheCoilsLag() throws {
        var queue = PadSendQueue()
        let step = PadSendQueue.interval
        let speech = Speech(full: Array(repeating: 23, count: 120), small: Array(repeating: 7, count: 58))
        queue.addSpeaker(speech, now: 0)
        queue.addCoils(Array(0..<128), now: 0)
        let both = try XCTUnwrap(queue.next(now: 0))
        XCTAssertEqual(both.count, 206)
        XCTAssertEqual(both[0], 0x33)
        XCTAssertEqual(Array(both[11...14]), [0xD2, 64, 0, 1])
        XCTAssertEqual(Array(both[141...143]), [0xD3, 29, 7])
        let crc = DualSenseHID.crc32(seed: 0xA2, both[..<202])
        XCTAssertEqual(Array(both[202...]), withUnsafeBytes(of: crc.littleEndian) { Array($0) })
        XCTAssertNil(queue.next(now: step), "one report per two blocks")

        queue.addCoils(Array(0..<128), now: 2 * step)
        queue.addCoils(Array(0..<128), now: 2 * step)
        queue.addSpeaker(speech, now: 2 * step)
        XCTAssertEqual(queue.next(now: 2 * step)?.count, 142)
        XCTAssertEqual(queue.next(now: 4 * step)?.count, 206)

        queue.addSpeaker(speech, now: 6 * step)
        let alone = try XCTUnwrap(queue.next(now: 6 * step))
        XCTAssertEqual(alone.count, 142)
        XCTAssertEqual(Array(alone[11...13]), [0xD3, 60, 23])
        XCTAssertFalse(queue.pending)
    }

    func testBacklogExpiresWithoutBursting() throws {
        var queue = PadSendQueue()
        for i in 0..<20 { queue.addCoils(Array(repeating: UInt8(i), count: 128), now: 0) }
        XCTAssertEqual(queue.dropped, 36)
        XCTAssertEqual(queue.next(now: 0)?[10], 18)
        XCTAssertNil(queue.next(now: 0.002))
        XCTAssertNil(queue.next(now: 0.1))
        XCTAssertFalse(queue.pending)
    }

    #if os(macOS) && DEBUG
    func testSilentMixedLink() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["PF_MIXED_BENCH"] == "1")
        guard let link = BluetoothPad() else { throw XCTSkip("No Bluetooth pad") }
        link.diagnostics("Silent BT")
        let start = ProcessInfo.processInfo.systemUptime
        for i in 0..<188 {
            link.silentTick(i)
            while ProcessInfo.processInfo.systemUptime < start + Double(i+1)*PadSendQueue.interval {
                link.pump()
                CFRunLoopRunInMode(.defaultMode, 0.001, true)
            }
        }
        if !link.close() { _ = Unmanaged.passRetained(link) }
        print("SILENT",link.summary(ProcessInfo.processInfo.systemUptime-start, finished:true).summary)
    }
    #endif

    func testGameSoundBecomesSpeakerReports() throws {
        let speaker = try XCTUnwrap(SpeakerReports())
        XCTAssertEqual(speaker.push([Float](repeating: 0, count: 4096)).count, 0)
        let tone = (0..<8192).map { 0.5 * sin(Float($0 / 2) * 0.1) }
        let speech = try XCTUnwrap(speaker.push(tone).first)
        XCTAssertEqual(speech.full.count, 120)
        XCTAssertEqual(speech.small.count, 58)
        XCTAssertNotEqual(speech.full.max(), 0)
        XCTAssertNotEqual(speech.small.max(), 0)
    }
}
