#if os(macOS)
import CoreImage
import CoreVideo
import XCTest
@testable import PunktfunkKit

final class LiveStreamTests: XCTestCase {
    func testAMFRoundTrip() {
        let data = AMF.encode([.string("onStatus"), .number(0), .null, .object([("code", .string("ok"))])])
        let values = AMF.decode(data)
        XCTAssertEqual(values.count, 4)
        XCTAssertEqual(values[0].string, "onStatus")
        XCTAssertEqual(values[3]["code"]?.string, "ok")
    }

    func testChunkRoundTrip() throws {
        var size = Data(); size.append(be: UInt32(4096), bytes: 4)
        let messages = [
            RTMPMessage(type: 1, payload: size),
            RTMPMessage(type: 9, stream: 1, timestamp: 40, payload: Data((0..<9000).map { UInt8($0 % 251) })),
            RTMPMessage(type: 8, stream: 1, timestamp: 0x0100_0000, payload: Data(count: 5000)),
        ]
        var wire = Data()
        for message in messages { wire += message.chunks(csid: 4, size: 4096) }
        var reader = RTMPReader()
        var got: [RTMPMessage] = []
        var at = 0
        while at < wire.count {
            got += try reader.feed(wire.subdata(in: at..<min(at + 777, wire.count)))
            at += 777
        }
        XCTAssertEqual(got, messages)
    }

    func testTargetParsing() {
        let twitch = RTMPPublisher.Target("rtmp://live.twitch.tv/app")
        XCTAssertEqual(twitch?.port, 1935)
        XCTAssertEqual(twitch?.app, "app")
        XCTAssertEqual(RTMPPublisher.Target("rtmps://a.rtmps.youtube.com/live2")?.port, 443)
        XCTAssertNil(RTMPPublisher.Target("https://twitch.tv/x"))
        XCTAssertNil(RTMPPublisher.Target("rtmp://host"))
    }

    func testCameraStaysInsideTheCanvas() {
        let canvas = LiveBroadcaster.Canvas(height: 1080, portrait: true)
        XCTAssertEqual([canvas.width, canvas.height], [1080, 1920])
        let rect = LiveBroadcaster.Placement(x: 0.9, y: 0.99, width: 0.5).rect(canvas: canvas, aspect: 16.0 / 9)
        XCTAssertEqual(rect.maxX, 1080, accuracy: 0.01)
        XCTAssertEqual(rect.minY, 0, accuracy: 0.01)
    }

    func testFitAndTallBoxes() {
        let portrait = LiveBroadcaster.Canvas(height: 1080, portrait: true)
        let fit = LiveBroadcaster.Placement.fit(aspect: 16.0 / 9, canvas: portrait)
        XCTAssertEqual(fit.width, 1, accuracy: 0.001)
        XCTAssertEqual(fit.rect(canvas: portrait, aspect: 16.0 / 9).midY, 960, accuracy: 1)
        let rect = LiveBroadcaster.Placement(x: 0, y: 0, width: 1)
            .rect(canvas: .init(height: 1080), aspect: 0.5)
        XCTAssertEqual(rect.size.width / rect.size.height, 0.5, accuracy: 0.001)
    }

    func testOnlyAMatchingPictureSkipsTheScaler() throws {
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(nil, 1920, 1080, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, nil, &buffer)
        let image = try XCTUnwrap(buffer)
        XCTAssertTrue(LiveBroadcaster.ready(image, for: .init(height: 1080)))
        XCTAssertFalse(LiveBroadcaster.ready(image, for: .init(height: 720)))
        CVBufferSetAttachment(
            image, kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_SMPTE_ST_2084_PQ,
            .shouldPropagate)
        XCTAssertFalse(LiveBroadcaster.ready(image, for: .init(height: 1080)))
    }

    func testMirrorSwapsLeftAndRight() {
        let red = CIImage(color: .red).cropped(to: CGRect(x: 0, y: 0, width: 2, height: 1))
        let image = CIImage(color: .blue).cropped(to: CGRect(x: 2, y: 0, width: 2, height: 1)).composited(over: red)
        let flipped = LiveBroadcaster.mirror(image)
        XCTAssertEqual(flipped.extent, image.extent)
        var pixel = [UInt8](repeating: 0, count: 4)
        CIContext().render(
            flipped, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
        XCTAssertGreaterThan(pixel[2], pixel[0])
    }

    func testAnyShapeOfFrame() {
        typealias Canvas = LiveBroadcaster.Canvas
        XCTAssertEqual(Canvas(ratio: (16, 9), shortSide: 1080), Canvas(height: 1080))
        XCTAssertEqual(Canvas(ratio: (4, 5), shortSide: 1080), Canvas(width: 1080, height: 1350))
        XCTAssertEqual(Canvas(width: 1001, height: 99_999), Canvas(width: 1000, height: 3840))
    }

    func testVoiceIsMixedIntoTheGame() {
        var stereo: [Float] = [0.2, 0.4, 0.6, 0.8]
        var voice: [Float] = [0.5, 0.9, 0.1]
        LiveBroadcaster.mix(&stereo, voice: &voice, game: 0.5, mic: 2)
        XCTAssertEqual(stereo, [1, 1, 1, 1])
        XCTAssertEqual(voice, [0.1])
    }

    func testVideoTags() {
        XCTAssertEqual([UInt8](LiveBroadcaster.videoTag(hevc: false, key: true, header: false, Data())), [0x17, 1, 0, 0, 0])
        XCTAssertEqual([UInt8](LiveBroadcaster.videoTag(hevc: true, key: true, header: true, Data())), [0x90] + Array("hvc1".utf8))
        XCTAssertEqual([UInt8](LiveBroadcaster.videoTag(hevc: true, key: false, header: false, Data())), [0xA3] + Array("hvc1".utf8))
    }

    func testPublishToLocalServer() throws {
        guard let server = ProcessInfo.processInfo.environment["PUNKTFUNK_LIVE_URL"] else {
            throw XCTSkip("needs a local RTMP listener")
        }
        final class Marker {}
        let marker = Marker()
        let source = ObjectIdentifier(marker)
        let live = LiveBroadcaster()
        let on = expectation(description: "live")
        live.onState = { state in
            if state == .live { on.fulfill() }
            if case .failed(let why) = state { XCTFail(why) }
        }
        let env = ProcessInfo.processInfo.environment
        live.attach(source)
        var places = [LiveBroadcaster.Destination(name: "one", server: server, key: "test")]
        if let other = env["PUNKTFUNK_LIVE_URL2"] { places.append(.init(name: "two", server: other, key: "test")) }
        live.start(.init(
            destinations: places, height: 720, fps: 45, videoKbps: 3000,
            portrait: env["PUNKTFUNK_LIVE_PORTRAIT"] != nil, hevc: env["PUNKTFUNK_LIVE_HEVC"] != nil), source: source)
        wait(for: [on], timeout: 10)
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(
            nil, 1920, 1080, kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange,
            [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary] as CFDictionary, &buffer)
        let image = try XCTUnwrap(buffer)
        var face: CVPixelBuffer?
        CVPixelBufferCreate(
            nil, 1280, 720, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
            [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary] as CFDictionary, &face)
        let camera = try XCTUnwrap(face)
        CVPixelBufferLockBaseAddress(camera, [])
        memset(CVPixelBufferGetBaseAddressOfPlane(camera, 0), 235, CVPixelBufferGetBytesPerRowOfPlane(camera, 0) * 720)
        memset(CVPixelBufferGetBaseAddressOfPlane(camera, 1), 60, CVPixelBufferGetBytesPerRowOfPlane(camera, 1) * 360)
        CVPixelBufferUnlockBaseAddress(camera, [])
        if env["PUNKTFUNK_LIVE_PORTRAIT"] != nil { live.setGame(.init(x: 0, y: 0.55, width: 1)) }
        live.setCamera(on: true, device: nil, layout: .init(x: 0.6, y: 0.05, width: 0.35))
        Thread.sleep(forTimeInterval: 0.2)
        live.cameraImage(camera)
        var phase = 0.0
        for frame in 0..<300 {
            CVPixelBufferLockBaseAddress(image, [])
            memset(CVPixelBufferGetBaseAddressOfPlane(image, 0), Int32(frame % 200),
                   CVPixelBufferGetBytesPerRowOfPlane(image, 0) * 1080)
            CVPixelBufferUnlockBaseAddress(image, [])
            live.video(image, from: source)
            var tone = [Float]()
            for _ in 0..<800 { let s = Float(sin(phase)) * 0.2; tone += [s, s]; phase += 0.0576 }
            tone.withUnsafeBufferPointer { live.audio($0, channels: 2, rate: 48_000, from: source) }
            Thread.sleep(forTimeInterval: 1.0 / 60)
        }
        Thread.sleep(forTimeInterval: 0.5)
        live.stop()
        Thread.sleep(forTimeInterval: 0.5)
    }
}
#endif
