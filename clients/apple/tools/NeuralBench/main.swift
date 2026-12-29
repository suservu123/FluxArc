import AppKit
import AVFoundation
import Darwin
import PunktfunkKit
import PunktfunkShared
import VideoToolbox

func option(_ name: String, _ fallback: String = "") -> String {
    guard let i = CommandLine.arguments.firstIndex(of: "--" + name), i + 1 < CommandLine.arguments.count else { return fallback }
    return CommandLine.arguments[i + 1]
}

func fail(_ text: String) -> Never {
    FileHandle.standardError.write(Data((text + "\n").utf8))
    exit(1)
}

func percentile(_ values: [Double], _ share: Double) -> Double {
    guard !values.isEmpty else { return 0 }
    let sorted = values.sorted()
    return sorted[min(sorted.count - 1, Int(Double(sorted.count) * share))]
}

struct Shown { let id: Int; let arrived: Double; let presented: Double }

let offscreen = option("offscreen", "off") == "on"

final class Bench: @unchecked Sendable {
    let input = option("input"), hz = Double(option("hz", "60"))!, seconds = Double(option("seconds", "60"))!
    let target = option("target", "uhd"), out = option("out", "bench")
    let presenter: MetalVideoPresenter
    let stage: NeuralStage?
    var samples: [CMSampleBuffer] = []
    var decoder: VTDecompressionSession!
    let lock = NSLock()
    var shown: [Shown] = []
    var ready: (CVPixelBuffer, Int, Double)?
    var replaced = 0
    let signal = DispatchSemaphore(value: 0)
    var done = false
    let finished = DispatchSemaphore(value: 0)
    var compose: [Double] = [], gpu: [Double] = []
    var ticks: [(Double, Int, Int, Double)] = []
    var recorder: Recorder?
    var peak: Int64 = 0

    init() {
        guard let presenter = MetalVideoPresenter.make() else { fail("no Metal") }
        self.presenter = presenter
        var settings = NeuralSettings()
        settings.mode = NeuralMode(rawValue: option("mode", "off")) ?? .off
        settings.strength = Double(option("strength", "\(settings.strength)"))!
        settings.characterDetail = Double(option("character", "\(settings.characterDetail)"))!
        settings.stability = Double(option("stability", "\(settings.stability)"))!
        settings.adaptive = option("adaptive", "on") == "on"
        let height = Int(option("height", "0"))!
        let plan = height > 0 ? NeuralPlan(network: option("network", "small") == "ht" ? .ht : .small, height: height) : nil
        stage = NeuralStage(device: MTLCreateSystemDefaultDevice()!, settings: settings, hz: hz, plan: plan)
        if settings.mode != .off, stage == nil { fail("neural stage unavailable") }
        load()
        if !option("record").isEmpty { recorder = Recorder(path: option("record"), hz: hz) }
    }

    func load() {
        let asset = AVURLAsset(url: URL(fileURLWithPath: input))
        guard let reader = try? AVAssetReader(asset: asset), let track = asset.tracks(withMediaType: .video).first else { fail("no video") }
        let start = Double(option("from", "0"))!, length = Double(option("clip", "\(seconds)"))!
        reader.timeRange = CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600), duration: CMTime(seconds: min(length, seconds), preferredTimescale: 600))
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        reader.add(output)
        reader.startReading()
        while let sample = output.copyNextSampleBuffer() { if CMSampleBufferGetNumSamples(sample) > 0 { samples.append(sample) } }
        guard let format = samples.first.flatMap(CMSampleBufferGetFormatDescription) else { fail("no samples") }
        let ten = option("ten", "off") == "on"
        let attributes = [kCVPixelBufferPixelFormatTypeKey: ten ? kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange : kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                          kCVPixelBufferMetalCompatibilityKey: true, kCVPixelBufferIOSurfacePropertiesKey: [:] as [CFString: Any]] as CFDictionary
        VTDecompressionSessionCreate(allocator: nil, formatDescription: format,
            decoderSpecification: [kVTVideoDecoderSpecification_RequireHardwareAcceleratedVideoDecoder: true] as CFDictionary,
            imageBufferAttributes: attributes, outputCallback: nil, decompressionSessionOut: &decoder)
        guard decoder != nil else { fail("no decoder") }
        VTSessionSetProperty(decoder, key: kVTDecompressionPropertyKey_RealTime, value: kCFBooleanTrue)
    }

    func decode(_ index: Int) -> CVPixelBuffer? { decode(samples[index % samples.count]) }

    func decode(_ sample: CMSampleBuffer) -> CVPixelBuffer? {
        var image: CVPixelBuffer?
        VTDecompressionSessionDecodeFrame(decoder, sampleBuffer: sample, flags: [], infoFlagsOut: nil) { _, _, buffer, _, _ in image = buffer }
        return image
    }

    func feed() {
        if let stage {
            guard let first = decode(0) else { fail("decode") }
            let deadline = CACurrentMediaTime() + 40
            while stage.drain().state == "Loading", CACurrentMediaTime() < deadline { usleep(50000) }
            for _ in 0..<120 { stage.submit(first, isHDR: option("hdr") == "on") { _ in }; usleep(16000) }
            _ = stage.drain()
        }
        let start = CACurrentMediaTime() + 0.2, count = Int(seconds * hz)
        var last = start
        let loopback = option("tcp") == "on" ? Loopback(samples) : nil
        loopback?.send(from: start, hz: hz, count: count)
        for index in 0..<count {
            guard let image = loopback.map({ $0.next(index).flatMap(decode) }) ?? decode(index) else { continue }
            let due = loopback == nil ? start + Double(index) / hz : 0, wait = due - CACurrentMediaTime()
            if wait > 0 { usleep(UInt32(wait * 1e6)) }
            let arrived = CACurrentMediaTime()
            let deliver: @Sendable (CVPixelBuffer) -> Void = { [self] frame in
                lock.withLock {
                    if ready != nil { replaced += 1 }
                    ready = (frame, index, arrived)
                }
                signal.signal()
                recorder?.add(source: image, output: frame, index: index)
                if option("ten") == "on", index % 60 == 59 { compare(image, frame) }
            }
            if let stage { stage.submit(image, isHDR: option("hdr") == "on", then: deliver) } else { deliver(image) }
            if arrived - last >= 1 || index == count - 1 {
                let span = arrived - last
                last = arrived
                if let report = stage?.drain() {
                    compose += report.composeMs; gpu += report.gpuMs
                    peak = max(peak, report.memory)
                    let rate = Double(report.inferences) / span
                    let label = "\(report.network) \(report.height)p"
                    ticks.append((rate, report.height, report.enhanced, report.inferences > 0 ? report.inferenceMs / Double(report.inferences) : 0))
                    recorder?.stats(ai: rate, label: label)
                    if option("verbose") == "on" {
                        print(String(format: "%5.1fs AI %.1f Hz %@ infer %.0f ms age %.0f ms compose p95 %.1f gpu %.1f enhanced %d bypassed %d cuts %d found %d",
                                     arrived - start, rate, label, ticks.last!.3, report.inferences > 0 ? report.ageMs / Double(report.inferences) : 0,
                                     percentile(report.composeMs, 0.95), percentile(report.gpuMs, 0.5), report.enhanced, report.bypassed, report.cuts, report.found ? 1 : 0))
                        fflush(stdout)
                    }
                }
                lock.withLock { recorder?.shown(fps: Double(shown.filter { $0.presented > arrived - 1 }.count)) }
            }
        }
        usleep(300000)
        done = true
        signal.signal()
        recorder?.finish()
        summary(start: start, count: count)
    }

    func compare(_ a: CVPixelBuffer, _ b: CVPixelBuffer) {
        for buffer in [a, b] { CVPixelBufferLockBaseAddress(buffer, .readOnly) }
        defer { for buffer in [a, b] { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) } }
        var sums = (0.0, 0.0, 0.0, 0.0)
        for row in stride(from: 0, to: CVPixelBufferGetHeight(a), by: 8) {
            let x = (CVPixelBufferGetBaseAddressOfPlane(a, 0)! + row * CVPixelBufferGetBytesPerRowOfPlane(a, 0)).assumingMemoryBound(to: UInt16.self)
            let y = (CVPixelBufferGetBaseAddressOfPlane(b, 0)! + row * CVPixelBufferGetBytesPerRowOfPlane(b, 0)).assumingMemoryBound(to: UInt16.self)
            for column in stride(from: 0, to: CVPixelBufferGetWidth(a), by: 8) {
                let p = Double(x[column] >> 6), q = Double(y[column] >> 6)
                sums = (sums.0 + p, sums.1 + q, sums.2 + abs(p - q), sums.3 + 1)
            }
        }
        print(String(format: "ten-bit luma mean %.1f -> %.1f, mean change %.2f of 1023", sums.0 / sums.3, sums.1 / sums.3, sums.2 / sums.3))
    }

    func render() {
        var drawing: (Int, Double)?
        if offscreen {
            presenter.onGPUTime = { [self] _, end in
                lock.withLock { if let (id, arrived) = drawing { shown.append(Shown(id: id, arrived: arrived, presented: end)) } }
                finished.signal()
            }
        }
        while !done {
            signal.wait()
            guard let (frame, id, arrived) = lock.withLock({ defer { ready = nil }; return ready }) else { continue }
            if offscreen {
                lock.withLock { drawing = (id, arrived) }
                if presenter.render(frame, onPresented: { _ in }) { _ = finished.wait(timeout: .now() + 0.1) }
                continue
            }
            presenter.render(frame, onPresented: { [self] at in
                guard at != nil else { return }
                let now = CACurrentMediaTime()
                lock.withLock { shown.append(Shown(id: id, arrived: arrived, presented: now - Double(nowNs() - at!) / 1e9)) }
            })
        }
    }

    func nowNs() -> Int64 {
        var t = timespec()
        clock_gettime(CLOCK_REALTIME, &t)
        return Int64(t.tv_sec) * 1_000_000_000 + Int64(t.tv_nsec)
    }

    func summary(start: Double, count: Int) {
        let rows = lock.withLock { shown }.sorted { $0.presented < $1.presented }
        let gaps = zip(rows.dropFirst(), rows).map { ($0.presented - $1.presented) * 1000 }
        let delay = rows.map { ($0.presented - $0.arrived) * 1000 }
        let unique = Set(rows.map(\.id)).count
        var usage = rusage_info_v4()
        withUnsafeMutablePointer(to: &usage) { p in
            p.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { _ = proc_pid_rusage(getpid(), RUSAGE_INFO_V4, $0) }
        }
        func r(_ v: Double) -> Double { (v * 100).rounded() / 100 }
        let span = (rows.last?.presented ?? 0) - (rows.first?.presented ?? 0)
        let result: [String: Any] = [
            "transport": option("tcp") == "on" ? "TCP 127.0.0.1" : "file",
            "kind": offscreen ? "offline: local decode, time of GPU finish, display asleep, no network" : "local decode + real window (no network)", "input": (input as NSString).lastPathComponent, "hz": hz, "target": target,
            "mode": option("mode", "off"), "network": option("network", "small"), "height": Int(option("height", "0"))!, "seconds": seconds,
            "sent": count, "presented": rows.count, "unique": unique, "dropped": count - unique, "replaced": replaced,
            "late": delay.filter { $0 > 1000 / hz }.count,
            "presentedFPS": r(Double(max(0, rows.count - 1)) / max(span, 0.001)),
            "frameP50": r(percentile(gaps, 0.5)), "frameP95": r(percentile(gaps, 0.95)), "frameP99": r(percentile(gaps, 0.99)),
            "aiHz": r(ticks.map(\.0).reduce(0, +) / Double(max(1, ticks.count))), "aiHeights": Array(Set(ticks.map(\.1))).sorted(),
            "inferMs": r(percentile(ticks.map(\.3), 0.5)),
            "composeP50": r(percentile(compose, 0.5)), "composeP95": r(percentile(compose, 0.95)), "composeP99": r(percentile(compose, 0.99)),
            "composeGpuP50": r(percentile(gpu, 0.5)), "composeGpuP95": r(percentile(gpu, 0.95)),
            "decodedToGlassP50": r(percentile(delay, 0.5)), "decodedToGlassP95": r(percentile(delay, 0.95)), "decodedToGlassP99": r(percentile(delay, 0.99)),
            "footprintMB": Int(usage.ri_phys_footprint >> 20), "peakFootprintMB": Int(usage.ri_lifetime_max_phys_footprint >> 20), "networkMB": peak >> 20,
        ]
        let data = try! JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys])
        try! data.write(to: URL(fileURLWithPath: out + ".json"))
        let csv = "id,arrived,presented\n" + rows.map { "\($0.id),\($0.arrived - start),\($0.presented - start)" }.joined(separator: "\n")
        try! csv.write(toFile: out + ".csv", atomically: true, encoding: .utf8)
        print(String(data: data, encoding: .utf8)!)
        exit(0)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let bench = Bench()
let picture = bench.target == "retina" ? CGSize(width: 3456, height: 1944) : CGSize(width: 3840, height: 2160)
let window = NSWindow(contentRect: NSRect(x: 60, y: 60, width: 960, height: 540), styleMask: [.titled], backing: .buffered, defer: false)
window.title = "Neural bench"
let view = NSView(frame: window.contentLayoutRect)
view.wantsLayer = true
bench.presenter.layer.frame = view.bounds
bench.presenter.setDrawableTarget(picture)
view.layer!.addSublayer(bench.presenter.layer)
window.contentView = view
window.level = .floating
window.orderFrontRegardless()
let activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .latencyCritical], reason: "bench")
for (name, body) in [("feed", bench.feed), ("render", bench.render)] {
    let thread = Thread { body() }
    thread.name = name
    thread.qualityOfService = .userInteractive
    thread.start()
}
app.run()
