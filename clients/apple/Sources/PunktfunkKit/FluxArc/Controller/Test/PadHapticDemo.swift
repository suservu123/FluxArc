import AVFoundation
import Foundation

// MARK: - HapticDemo
// Test patterns: samples, sound and Bluetooth packets for each rumble demo. Links: DualSenseHID.swift.
public enum HapticDemo: String, CaseIterable, Identifiable {
    case leftRight = "Left → Right"
    case heartbeat = "Heartbeat"
    case footsteps = "Footsteps"
    case engine = "Engine rev"
    case rain = "Rain"
    case sweep = "Frequency sweep"
    case continuous = "Continuous 8 s"
    case bow = "Bow shot"
    case machineGun = "Machine gun"
    case shotgun = "Shotgun"
    case flame = "Flamethrower"

    public var id: String { rawValue }

    public var seconds: Double { self == .continuous ? 8 : 2 }

    func samples() -> [Float] {
        let rate: Float = 48_000
        var out = [Float](repeating: 0, count: Int(rate * 2) * 2)
        func tap(_ at: Float, _ hz: Float, _ length: Float, left: Float, right: Float) {
            let first = Int(at * rate)
            for i in 0..<Int(length * rate) where (first + i) * 2 + 1 < out.count {
                let t = Float(i) / rate
                let v = sin(2 * .pi * hz * t) * (1 - t / length) * min(t / 0.004, 1)
                out[(first + i) * 2] += v * left
                out[(first + i) * 2 + 1] += v * right
            }
        }
        switch self {
        case .leftRight:
            for i in 0..<4 {
                let left: Float = i % 2 == 0 ? 1 : 0
                tap(Float(i) * 0.5, 120, 0.3, left: left, right: 1 - left)
            }
        case .heartbeat:
            for beat: Float in [0, 0.9] {
                tap(beat, 55, 0.14, left: 1, right: 1)
                tap(beat + 0.22, 48, 0.2, left: 0.6, right: 0.6)
            }
        case .footsteps:
            for i in 0..<5 {
                let left: Float = i % 2 == 0 ? 0.9 : 0.1
                tap(Float(i) * 0.38, 90, 0.07, left: left, right: 1 - left)
                tap(Float(i) * 0.38 + 0.03, 260, 0.03, left: left * 0.5, right: (1 - left) * 0.5)
            }
        case .rain:
            var seed: UInt32 = 7
            func next() -> Float {
                seed = seed &* 1_664_525 &+ 1_013_904_223
                return Float(seed >> 16) / 65_535
            }
            for i in 0..<160 {
                let side = next()
                tap(Float(i) * 0.012 + next() * 0.01, 250 + next() * 200, 0.012,
                    left: side * 0.5, right: (1 - side) * 0.5)
            }
        case .bow:
            tap(0, 70, 0.3, left: 1, right: 1)
            tap(0.1, 180, 0.2, left: 1, right: 1)
        case .shotgun:
            tap(0, 50, 0.5, left: 1, right: 1)
            tap(0, 140, 0.25, left: 1, right: 1)
        case .machineGun:
            for i in 0..<22 {
                tap(Float(i) * 0.09, 120, 0.07, left: 0.8, right: 1)
                tap(Float(i) * 0.09, 60, 0.07, left: 0.6, right: 0.8)
            }
        case .flame:
            var seed: UInt32 = 11
            func next() -> Float {
                seed = seed &* 1_664_525 &+ 1_013_904_223
                return Float(seed >> 16) / 65_535
            }
            for i in 0..<200 {
                tap(Float(i) * 0.01, 60 + next() * 90, 0.05, left: 0.6 + 0.4 * next(), right: 0.6 + 0.4 * next())
            }
        case .continuous:
            out = [Float](repeating: 0, count: 48_000 * 8 * 2)
            for i in 0..<out.count / 2 {
                let fade = min(Float(i) / 4_800, Float(out.count / 2 - i) / 4_800, 1)
                let v = 0.3 * fade * sin(2 * .pi * 80 * Float(i) / rate)
                out[i * 2] = v
                out[i * 2 + 1] = v
            }
        case .engine, .sweep:
            var phase: Float = 0
            for i in 0..<out.count / 2 {
                let progress = Float(i) / Float(out.count / 2)
                let hz = self == .engine ? 35 + 90 * progress * progress : 30 * pow(16, progress)
                phase += 2 * .pi * hz / rate
                var v = sin(phase) * min(progress / 0.05, (1 - progress) / 0.05, 1)
                if self == .engine { v *= 0.5 + 0.5 * progress }
                out[i * 2] = v
                out[i * 2 + 1] = v
            }
        }
        return out.map { max(-1, min(1, $0)) }
    }

    func sound() -> [Float]? {
        let rate: Float = 48_000
        var mono = [Float](repeating: 0, count: Int(rate * 2))
        var seed: UInt32 = 19
        func noise() -> Float {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Float(seed >> 16) / 32_768 - 1
        }
        func add(_ at: Float, _ length: Float, _ body: (Float) -> Float) {
            let first = Int(at * rate)
            for i in 0..<Int(length * rate) where first + i < mono.count {
                mono[first + i] += body(Float(i) / rate)
            }
        }
        var low: Float = 0
        switch self {
        case .bow:
            add(0, 0.25) { t in
                (sin(2 * .pi * 190 * t) + 0.5 * sin(2 * .pi * 380 * t) + 0.3 * sin(2 * .pi * 570 * t))
                    * exp(-t * 18) * 0.55
            }
            add(0.04, 0.4) { t in
                low += (noise() - low) * (0.05 + 0.6 * t / 0.4)
                return low * sin(.pi * t / 0.4) * 0.8
            }
        case .machineGun:
            for i in 0..<22 {
                add(Float(i) * 0.09, 0.07) { t in
                    (noise() * 0.7 + sin(2 * .pi * 170 * t) * 0.6) * exp(-t * 70)
                }
            }
        case .shotgun:
            add(0, 0.6) { t in
                low += (noise() - low) * 0.25
                return (low * 1.6 + sin(2 * .pi * 80 * t) * 0.7) * exp(-t * 9)
            }
        case .flame:
            add(0, 2) { t in
                low += (noise() - low) * 0.12
                return low * (1.1 + 0.35 * sin(2 * .pi * 9 * t))
            }
        default: return nil
        }
        return mono.flatMap { let v = max(-1, min(1, $0)); return [v, v] }
    }

    public static func bluetoothInterval(blocks: Int) -> Double { Double(blocks) * 32 / 3000 }

    static func bluetoothLayout(blocks: Int) -> (id: UInt8, size: Int) {
        switch blocks {
        case 8: (0x39, 547)
        case 4: (0x35, 334)
        default: (0x32, 142)
        }
    }

    func bluetoothReports(strength: Float, blocks: Int = 2) -> [[UInt8]] {
        let pcm = samples()
        var coil: [UInt8] = []
        for start in stride(from: 0, to: pcm.count - 31, by: 32) {
            for side in 0..<2 {
                let mean = (0..<16).reduce(Float(0)) { $0 + pcm[start + $1 * 2 + side] } / 16
                let value = max(-127, min(127, mean * 127 * strength))
                coil.append(UInt8(bitPattern: Int8(value)))
            }
        }
        coil += [UInt8](repeating: 0, count: 3 * 128)
        return stride(from: 0, to: coil.count, by: blocks * 64).enumerated().map { index, start in
            Self.bluetoothReport(coil[start..<min(start + blocks * 64, coil.count)], index: index, blocks: blocks)
        }
    }

    static func bluetoothReport(_ coil: ArraySlice<UInt8>, index: Int, blocks: Int) -> [UInt8] {
        let layout = bluetoothLayout(blocks: blocks)
        var report = [UInt8](repeating: 0, count: layout.size)
        report[0] = layout.id
        report[1] = UInt8(index & 0x0F) << 4
        report[2] = 0x91
        report[3] = 4
        report[4] = 0x66
        report[5] = 128
        report[6] = 128
        report[7] = UInt8(truncatingIfNeeded: index * blocks)
        for chunk in 0..<blocks / 2 {
                let at = 8 + chunk * 130
                report[at] = 0xD2
                report[at + 1] = 64
                let from = coil.startIndex + chunk * 128
                for i in 0..<max(0, min(128, coil.endIndex - from)) { report[at + 2 + i] = coil[from + i] }
            }
        let end = layout.size - 4
        let crc = DualSenseHID.crc32(seed: 0xA2, report[0..<end])
        for i in 0..<4 { report[end + i] = UInt8(truncatingIfNeeded: crc >> (8 * i)) }
        return report
    }

    public static let motorInterval = 0.04

    public func motorSteps() -> [(low: Float, high: Float)] {
        let pcm = samples()
        let size = Int(48_000 * Self.motorInterval) * 2
        return stride(from: 0, to: pcm.count, by: size).map { start in
            var peak: (low: Float, high: Float) = (0, 0)
            for i in stride(from: start, to: min(start + size, pcm.count) - 1, by: 2) {
                peak = (max(peak.low, abs(pcm[i])), max(peak.high, abs(pcm[i + 1])))
            }
            return peak
        }
    }
}
// End: HapticDemo

// MARK: - HapticLinkStats
// Counts what the Bluetooth link accepted or refused.
public struct HapticLinkStats: Equatable, Sendable {
    public var backend = ""
    public var reportBytes = 0
    public var intervalMs = 0.0
    public var total = 0, completed = 0, errors = 0, dropped = 0
    public var maxQueue = 0, underruns = 0
    public var seconds = 0.0
    public var finished = false
    private var latencies: [Double] = []
    private var dry: Double?

    public init() {}

    mutating func complete(sent: Double, done: Double, duration: Double) {
        completed += 1
        latencies.append((done - sent) * 1000)
        if let dry, done > dry + 0.001 { underruns += 1 }
        dry = max(dry ?? done, done) + duration
    }

    public var averageMs: Double { latencies.isEmpty ? 0 : latencies.reduce(0, +) / Double(latencies.count) }

    public func percentileMs(_ p: Double) -> Double {
        let sorted = latencies.sorted()
        return sorted.isEmpty ? 0 : sorted[min(sorted.count - 1, Int(Double(sorted.count) * p))]
    }

    public var kilobytesPerSecond: Double {
        seconds > 0 ? Double(completed * reportBytes) / seconds / 1000 : 0
    }

    var mixedBytes: Int?
    public var congested: Bool {
        dropped > 2 || (completed >= 10 && percentileMs(0.95) > intervalMs * 3)
    }
    public var summary: String {
        if let bytes = mixedBytes {
            let rate = Double(bytes) / max(0.001, seconds) / 1000
            return String(format: "%@ · %.1f kB/s\nHID avg %.1f / p95 %.1f ms · queue %d\ncompleted %d · expired blocks %d · errors %d",
                          backend, rate, averageMs, percentileMs(0.95), maxQueue, completed, dropped, errors)
        }
        return String(format: "%@ · %d B every %.1f ms · %.1f kB/s\nHID avg %.1f / p95 %.1f / p99 %.1f ms · queue %d\nsent %d/%d · dropped %d · errors %d · underruns ≈%d",
               backend, reportBytes, intervalMs, kilobytesPerSecond,
               averageMs, percentileMs(0.95), percentileMs(0.99), maxQueue,
               completed, total, dropped, errors, underruns)
    }
}
// End: HapticLinkStats

// MARK: - PadChime
// The short sound of the speaker test. Links: DualSenseHID.swift.
enum PadChime {
    static func samples(rate: Float) -> [Float] {
        [523.25, 659.25, 783.99, 1046.5].flatMap { (hz: Float) -> [Float] in
            let count = Int(rate * 0.28)
            return (0..<count).map { i in
                let t = Float(i) / rate, left = Float(count - i) / Float(count)
                return 0.7 * sin(2 * .pi * hz * t) * left * min(t / 0.01, 1)
            }
        }
    }

    static var route: [UInt8] {
        var d = [UInt8](repeating: 0, count: 47)
        d[0] = 0xA0; d[1] = 0x80; d[5] = 0x64; d[7] = 0x20 | DualSenseHID.micFilterBits; d[37] = 0x05
        return d
    }
}
// End: PadChime

#if os(macOS)
import CoreAudio
import GameController
import IOKit.hid
import os

// MARK: - PadHapticPlayer
// Plays a demo over USB or Bluetooth and stops it. Links: PadBluetooth.swift, PadAudio.swift,
// DualSenseHID.swift.
public final class PadHapticPlayer {
    private var engine: AVAudioEngine?

    public init() {}

    @discardableResult
    public func play(_ demo: HapticDemo, strength: Float) -> Bool {
        engine?.stop()
        engine = nil
        let strength = max(0, min(strength, 1.5)) * 2.5
        let sound = demo.sound()
        if sound != nil { PadAudioPlayer.send(PadChime.route) }
        guard let device = PadAudioPlayer.outputDevice(),
              playWired(device, demo.samples().map { max(-1, min(1, $0 * strength)) }, first: 2, sound: sound)
        else { return false }
        PadAudioPlayer.send([UInt8](repeating: 0, count: 47))
        return true
    }

    @discardableResult
    public func playChime(mixed: Bool = false, on controller: GCController? = nil,
                          progress: @escaping @Sendable (HapticLinkStats) -> Void = { _ in }) -> Bool {
        stop()
        guard !mixed, let device = PadAudioPlayer.outputDevice() else {
            return playChimeOverBluetooth(mixed, controller.flatMap(DualSenseHID.locationID(for:)), progress)
        }
        PadAudioPlayer.send(PadChime.route)
        return playWired(device, PadChime.samples(rate: 48_000).flatMap { [$0, $0] }, first: 0)
    }

    private func playChimeOverBluetooth(_ mixed: Bool, _ location: UInt32?,
                                         _ progress: @escaping @Sendable (HapticLinkStats) -> Void) -> Bool {
        guard BluetoothPad.attached(at: location) else { return false }
        let thread = Thread {
            guard let link = BluetoothPad(location: location) else { return }
            link.diagnostics(mixed ? "BT HD + speaker" : "BT speaker")
            let pcm = PadChime.samples(rate: 48_000).flatMap { [$0, $0] }
            let wave = mixed ? HapticDemo.leftRight.samples() : []
            let awake = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiated, .latencyCritical], reason: "DualSense Bluetooth speaker")
            func now() -> Double { ProcessInfo.processInfo.systemUptime }
            let start = now()
            let step = PadSendQueue.interval
            for offset in stride(from: 0, to: max(pcm.count,wave.count), by: 1024) {
                if Thread.current.isCancelled { break }
                let end = start + Double(offset / 1024 + 1)*step
                if offset < wave.count {
                    _ = link.push(coils: Array(wave[offset..<min(offset+1024,wave.count)]),gain:2,flush:false)
                }
                if offset < pcm.count {
                    var block = Array(pcm[offset..<min(offset+1024,pcm.count)])
                    block += [Float](repeating: 0, count: 1024 - block.count)
                    link.push(speaker: block)
                }
                while now() < end && !Thread.current.isCancelled {
                    link.pump()
                    CFRunLoopRunInMode(.defaultMode, 0.001, true)
                }
                if offset % 10240 == 0 { progress(link.summary(now()-start,finished:false)) }
            }
            ProcessInfo.processInfo.endActivity(awake)
            if !link.close() { _ = Unmanaged.passRetained(link) }
            progress(link.summary(now()-start,finished:true))
        }
        thread.qualityOfService = .userInteractive
        bluetooth = thread
        thread.start()
        return true
    }

    private func playWired(_ device: AudioDeviceID, _ pcm: [Float], first: Int, sound: [Float]? = nil) -> Bool {
        var device = device
        let engine = AVAudioEngine()
        guard let unit = engine.outputNode.audioUnit,
              AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0,
                                   &device, UInt32(MemoryLayout<AudioDeviceID>.size)) == noErr,
              let layout = AVAudioChannelLayout(layoutTag: kAudioChannelLayoutTag_DiscreteInOrder | 4)
        else { return false }
        let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channelLayout: layout)
        let position = OSAllocatedUnfairLock(initialState: 0)
        let source = AVAudioSourceNode(format: format) { _, _, frames, list in
            let buffers = UnsafeMutableAudioBufferListPointer(list)
            for buffer in buffers { memset(buffer.mData, 0, Int(buffer.mDataByteSize)) }
            guard buffers.count == 4 else { return noErr }
            let start = position.withLock { at in defer { at += Int(frames) }; return at }
            for side in 0..<2 {
                guard let out = buffers[first + side].mData?.assumingMemoryBound(to: Float.self)
                else { continue }
                for i in 0..<Int(frames) where (start + i) * 2 + side < pcm.count {
                    out[i] = pcm[(start + i) * 2 + side]
                }
            }
            if let sound {
                for side in 0..<2 {
                    guard let out = buffers[side].mData?.assumingMemoryBound(to: Float.self) else { continue }
                    for i in 0..<Int(frames) where (start + i) * 2 + side < sound.count {
                        out[i] = sound[(start + i) * 2 + side]
                    }
                }
            }
            return noErr
        }
        engine.attach(source)
        engine.connect(source, to: engine.outputNode, format: format)
        guard (try? engine.start()) != nil else { return false }
        self.engine = engine
        return true
    }

    private var bluetooth: Thread?

    private final class Shots: @unchecked Sendable {
        private let lock = NSLock()
        typealias Pattern = (coils: [Float], sound: [Float], gain: Float)
        private var next: Pattern?
        func put(_ pattern: Pattern) { lock.withLock { next = pattern } }
        func take() -> Pattern? { lock.withLock { defer { next = nil }; return next } }
    }

    private var shots = Shots()
    private var worker: Thread?
    private var workerLocation: UInt32?

    public func playOverBluetooth(
        _ demo: HapticDemo, on controller: GCController? = nil, blocks: Int = 2, strength: Float = 2.5,
        progress: @escaping @Sendable (HapticLinkStats) -> Void
    ) -> Bool {
        guard blocks == 2 else { return false }
        let location = controller.flatMap(DualSenseHID.locationID(for:))
        guard BluetoothPad.attached(at: location) else { return false }
        shots.put((demo.samples(), demo.sound() ?? [], strength))
        if let worker, !worker.isFinished, !worker.isCancelled, workerLocation == location { return true }
        worker?.cancel()
        let shots = shots
        let thread = Thread {
            guard let link = BluetoothPad(location: location) else { return }
            link.diagnostics("BT HD")
            let interval = PadSendQueue.interval
            let awake = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiated, .latencyCritical], reason: "DualSense Bluetooth haptics")
            defer { ProcessInfo.processInfo.endActivity(awake) }
            func now() -> Double { ProcessInfo.processInfo.systemUptime }
            var pattern: Shots.Pattern = ([], [], 0), sent = 0, start = now(), used = now()
            func slice(_ pcm: [Float]) -> [Float] {
                let from = sent * 1024
                guard from < pcm.count else { return [] }
                let part = Array(pcm[from..<min(from + 1024, pcm.count)])
                return part + [Float](repeating: 0, count: 1024 - part.count)
            }
            while !Thread.current.isCancelled && now() - used < 10 {
                if let fresh = shots.take() { (pattern, sent, start, used) = (fresh, 0, now(), now()) }
                if sent * 1024 < pattern.coils.count, now() >= start + Double(sent) * interval {
                    _ = link.push(coils: slice(pattern.coils), gain: pattern.gain, flush: false)
                    let sound = slice(pattern.sound)
                    if !sound.isEmpty { link.push(speaker: sound) }
                    sent += 1
                    used = now()
                    if sent * 1024 >= pattern.coils.count { progress(link.summary(now() - start, finished: true)) }
                }
                link.pump()
                CFRunLoopRunInMode(.defaultMode, 0.001, true)
            }
            if !link.close() { _ = Unmanaged.passRetained(link) }
        }
        thread.qualityOfService = .userInteractive
        (worker, workerLocation) = (thread, location)
        thread.start()
        return true
    }

    public func close() {
        stop()
        worker?.cancel()
        worker = nil
    }

    deinit { worker?.cancel() }

    public func stop() {
        if worker != nil { shots.put(([Float](repeating: 0, count: 3 * 1024), [], 1)) }
        bluetooth?.cancel()
        bluetooth = nil
        engine?.stop()
        engine = nil
    }
}
// End: PadHapticPlayer
#endif
