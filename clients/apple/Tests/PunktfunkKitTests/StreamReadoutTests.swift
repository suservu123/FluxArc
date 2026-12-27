#if os(macOS)
import Metal
import XCTest
@testable import PunktfunkKit

final class StreamReadoutTests: XCTestCase {
    func testRateFollowsTheTarget() {
        XCTAssertEqual(StreamReadout.rate(targets: [20, 20, 20, 20], automatic: true), .stable)
        XCTAssertEqual(StreamReadout.rate(targets: [20, 22, 24, 26], automatic: true), .rising)
        XCTAssertEqual(StreamReadout.rate(targets: [40, 40, 30, 28], automatic: true), .reducing)
        XCTAssertEqual(StreamReadout.rate(targets: [20, 40], automatic: false), .fixed)
        XCTAssertEqual(StreamReadout.rate(targets: [], automatic: true), .stable)
    }

    func testSyncNeedsAnAdaptivePanelAndAMatchingPace() {
        let adaptive = PanelInfo(minHz: 24, maxHz: 120), plain = PanelInfo(minHz: 60, maxHz: 60)
        XCTAssertEqual(StreamReadout.sync(allowed: true, panel: adaptive, screenHz: 72, fps: 71), .active)
        XCTAssertEqual(StreamReadout.sync(allowed: true, panel: adaptive, screenHz: 120, fps: 70), .waiting)
        XCTAssertEqual(StreamReadout.sync(allowed: true, panel: plain, screenHz: 60, fps: 60), .unsupported)
        XCTAssertEqual(StreamReadout.sync(allowed: false, panel: adaptive, screenHz: 60, fps: 60), .off)
        XCTAssertEqual(StreamReadout.sync(allowed: true, panel: nil, screenHz: nil, fps: 60), .waiting)
    }

    func testFrameTimeIsOneBar() {
        var r = StreamReadout()
        (r.streamHz, r.stages.decode, r.gpuMs, r.upscaleMs) = (60, 4.6, 8.1, 7.7)
        XCTAssertEqual(r.frameParts.map(\.kind), [.decode, .draw, .upscale, .free])
        XCTAssertEqual(r.frameParts.reduce(0) { $0 + $1.ms }, 1000 / 60, accuracy: 0.001)
        r.upscaleMs = 0
        XCTAssertEqual(r.frameParts.map(\.kind), [.decode, .draw, .free])
        r.streamHz = 120
        XCTAssertEqual(r.frameParts.map(\.kind), [.decode, .draw])
        XCTAssertEqual(r.frameMs, 1000 / 120, accuracy: 0.001)
        (r.fps, r.gpuMs, r.upscaleMs) = (97, 9.4, 9)
        XCTAssertEqual(r.frameMs, 1000 / 97, accuracy: 0.001)
        XCTAssertEqual(r.limit.map(\.kind), [.draw, .upscale])
        XCTAssertEqual(r.limit.reduce(0) { $0 + $1.ms }, 9.4, accuracy: 0.001)
        (r.gpuMs, r.upscaleMs) = (5, 4)
        XCTAssertTrue(r.limit.isEmpty)
        r.decodesOnGPU = true
        XCTAssertEqual(r.limit.map(\.kind), [.decode, .draw, .upscale])
        r.decodesOnGPU = false
        r.stages.decode = 10
        XCTAssertEqual(r.limit.map(\.kind), [.decode])
        r.fps = 119
        XCTAssertTrue(r.limit.isEmpty)
        (r.fps, r.stages.decode, r.gpuMs) = (97, 4, 5)
        XCTAssertTrue(r.isShort)
        XCTAssertTrue(r.limit.isEmpty)
    }

    func testInputDelayFromEventTimes() throws {
        var delay = InputDelay()
        XCTAssertNil(delay.drain())
        for i in 0..<10 { delay.note(.mouse, event: 5 + Double(i) * 0.004, sent: 5.001 + Double(i) * 0.004) }
        delay.note(.keyboard, event: 5.01, sent: 5.05)
        delay.note(.mouse, event: 900, sent: 6)
        delay.note(.mouse, event: 1, sent: 6)
        var r = StreamReadout()
        r.rttMs = 6
        r.input = try XCTUnwrap(delay.drain())
        XCTAssertEqual(r.input?.source, .desk)
        XCTAssertEqual(r.inputParts.map(\.kind), [.device, .mac, .network])
        XCTAssertEqual(r.inputParts.reduce(0) { $0 + $1.ms }, 6, accuracy: 0.02)
        XCTAssertNil(delay.drain())
        delay.note(.keyboard, event: 7, sent: 7.002)
        delay.note(.keyboard, event: 7.01, sent: 7.012)
        r.input = delay.drain()
        XCTAssertEqual(r.input?.source, .desk)
        XCTAssertEqual(try XCTUnwrap(r.input).reportMs, 4, accuracy: 0.001)
        delay.note(.controller, event: 8, sent: 8.001)
        for i in 0..<50 { delay.note(.mouse, event: 8 + Double(i) * 0.001, sent: 8.002 + Double(i) * 0.001) }
        XCTAssertEqual(delay.drain()?.source, .desk)
        delay.note(.controller, event: 9, sent: 9.001)
        XCTAssertEqual(delay.drain()?.source, .controller)
        delay.note(.controller, event: 10, sent: 10.001)
        for i in 0..<50 { delay.note(.mouse, event: 10 + Double(i) * 0.001, sent: 10.002 + Double(i) * 0.001) }
        XCTAssertEqual(delay.drain()?.source, .controller)
        delay.note(.keyboard, event: 11, sent: 11.001)
        XCTAssertEqual(delay.drain()?.source, .desk)
    }

    func testAControllerWithAnotherClockIsStillTheDeviceInUse() {
        var delay = InputDelay()
        delay.note(.mouse, event: 5, sent: 5.001)
        XCTAssertEqual(delay.drain()?.source, .desk)
        delay.note(.controller, event: 0, sent: 6)
        XCTAssertEqual(delay.drain()?.source, .controller)
        delay.note(.controller, event: 900, sent: 7)
        let read = delay.drain()
        XCTAssertEqual(read?.source, .controller)
        XCTAssertEqual(read?.macMs, 0)
        XCTAssertNil(delay.drain())
        XCTAssertEqual(InputDelay.aligned(900, now: 7, clocks: [50, 900.002]), 6.998, accuracy: 1e-6)
        XCTAssertEqual(InputDelay.aligned(6.999, now: 7, clocks: [6.9995]), 6.999)
        XCTAssertEqual(InputDelay.aligned(900, now: 7, clocks: [50]), 900)
    }

    func testUpscalingIsWhatTheDrawingLeaves() {
        var window = GPUWindow()
        window.record(0.008, drawing: 0.001, status: .init())
        window.record(0.010, drawing: 0.001, status: .init())
        XCTAssertEqual(window.meanMs, 9, accuracy: 0.001)
        XCTAssertEqual(window.scalingMs, 8, accuracy: 0.001)
    }

    func testDrawTimerFitsInsideTheWholeBuffer() throws {
        guard let device = MTLCreateSystemDefaultDevice(), let timer = DrawTimer(device: device),
              let buffer = device.makeCommandQueue()?.makeCommandBuffer() else { throw XCTSkip("no GPU counters") }
        let size = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 1024, height: 1024,
                                                            mipmapped: false)
        size.usage = .renderTarget
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = device.makeTexture(descriptor: size)
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        let time = timer.time(pass)
        let library = try device.makeLibrary(source: """
            vertex float4 corner(uint i [[vertex_id]]) { return float4(i == 1 ? 3 : -1, i == 2 ? 3 : -1, 0, 1); }
            fragment float4 grey() { return 0.5; }
            """, options: nil)
        let state = MTLRenderPipelineDescriptor()
        state.vertexFunction = library.makeFunction(name: "corner")
        state.fragmentFunction = library.makeFunction(name: "grey")
        state.colorAttachments[0].pixelFormat = .bgra8Unorm
        let encoder = try XCTUnwrap(buffer.makeRenderCommandEncoder(descriptor: pass))
        encoder.setRenderPipelineState(try device.makeRenderPipelineState(descriptor: state))
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        buffer.commit()
        buffer.waitUntilCompleted()
        let drawing = try XCTUnwrap(time())
        XCTAssertGreaterThan(drawing, 0)
        XCTAssertLessThanOrEqual(drawing, (buffer.gpuEndTime - buffer.gpuStartTime) * 1.1)
    }

    func testLatencyPartsWithAndWithoutHostTimings() {
        var r = StreamReadout()
        r.stages.host = 7
        r.stages.encode = 6
        r.stages.network = 8
        r.stages.display = 9
        XCTAssertEqual(r.latencyParts.map(\.kind), [.host, .encode, .network, .display])
        XCTAssertEqual(r.latencyParts.map(\.ms), [1, 6, 8, 9])
        r.stages = .init()
        r.stages.hostAndNetwork = 15
        XCTAssertEqual(r.latencyParts, [.init(.hostAndNetwork, 15)])
    }

    func testTraceKeepsOneMinute() {
        let full = (0..<100).reduce([Double]()) { StreamReadout.trace($0, adding: Double($1)) }
        XCTAssertEqual(full.count, StreamReadout.span)
        XCTAssertEqual(full.last, 99)
    }

    func testMacLoadReadsAShare() throws {
        var load = MacLoad()
        XCTAssertNil(load.cpu())
        Thread.sleep(forTimeInterval: 0.3)
        XCTAssertTrue((0...1).contains(try XCTUnwrap(load.cpu())))
        if let gpu = MacLoad.gpu() { XCTAssertTrue((0...1).contains(gpu)) }
    }
}
#endif
