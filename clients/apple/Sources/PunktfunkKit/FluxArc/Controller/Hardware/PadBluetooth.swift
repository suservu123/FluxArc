import AVFoundation
import os

// MARK: - CoilStream
// Haptic sample stream for the Bluetooth coils.
struct CoilStream {
    private var frames: [Float] = []
    private var bytes: [UInt8] = []
    private var quiet = 3

    mutating func push(_ stereo: [Float], gain: Float) -> [[UInt8]] {
        frames += stereo
        var used = 0
        var chunks: [[UInt8]] = []
        while frames.count - used >= 32 {
            for side in 0..<2 {
                let mean = (0..<16).reduce(Float(0)) { $0 + frames[used + $1 * 2 + side] } / 16
                bytes.append(UInt8(bitPattern: Int8(max(-127, min(127, mean * 127 * gain)))))
            }
            used += 32
            guard bytes.count == 128 else { continue }
            quiet = bytes.allSatisfy { $0 == 0 } ? min(quiet + 1, 4) : 0
            if quiet <= 3 { chunks.append(bytes) }
            bytes = []
        }
        frames.removeFirst(used)
        return chunks
    }
}
// End: CoilStream

// MARK: - PadSendQueue
// Limits how many Bluetooth reports are in flight. Links: PadHapticDemo.swift.
struct PadSendQueue {
    static let interval = 32.0 / 3000
    private struct Block {
        let bytes: [UInt8]
        let arrived: Double
    }
    private var coils: [Block] = []
    private var speaker: [(speech: Speech, arrived: Double)] = []
    private var due = 0.0
    private var sequence = 0
    private var packet = 0
    private(set) var dropped = 0

    var pending: Bool { !coils.isEmpty || !speaker.isEmpty }

    mutating func addCoils(_ chunk: [UInt8], now: Double) {
        guard chunk.count == 128 else { return }
        for start in [0, 64] {
            coils.append(Block(bytes: Array(chunk[start..<(start + 64)]), arrived: now))
        }
        while coils.count > 4 { coils.removeFirst(); dropped += 1 }
    }

    mutating func addSpeaker(_ speech: Speech, now: Double) {
        speaker.append((speech, now))
        if speaker.count > 3 { speaker.removeFirst(); dropped += 1 }
    }

    mutating func next(now: Double) -> [UInt8]? {
        guard pending, now >= due else { return nil }
        let step = Self.interval
        while let head = coils.first, now - head.arrived > 4 * step {
            coils.removeFirst(); dropped += 1
        }
        while let head = speaker.first, now - head.arrived > 8 * step {
            speaker.removeFirst(); dropped += 1
        }
        let start = max(due, now - 0.001)
        var report: [UInt8]
        if let first = coils.first {
            if coils.count == 1 && now - first.arrived < 1.5 * step { return nil }
            let lagging = coils.count > 2
            var bytes = coils.removeFirst().bytes
            bytes += coils.isEmpty ? [UInt8](repeating: 0, count: 64) : coils.removeFirst().bytes
            if !lagging && !speaker.isEmpty {
                report = SpeakerReports.report(speaker.removeFirst().speech, coils: bytes, index: packet)
                report[10] = UInt8(truncatingIfNeeded: sequence)
            } else {
                report = HapticDemo.bluetoothReport(bytes[...], index: packet, blocks: 2)
                report[7] = UInt8(truncatingIfNeeded: sequence)
            }
        } else if !speaker.isEmpty {
            report = SpeakerReports.report(speaker.removeFirst().speech, index: packet)
            report[10] = UInt8(truncatingIfNeeded: sequence)
        } else {
            return nil
        }
        report[1] = UInt8(packet & 15) << 4
        SpeakerReports.seal(&report)
        sequence += 2
        packet += 1
        due = start + 2 * step
        return report
    }
}
// End: PadSendQueue

// MARK: - Speech
// Constants for the speaker stream.
struct Speech {
    let full: [UInt8]
    let small: [UInt8]
}
// End: Speech

// MARK: - SpeakerReports
// Builds the Bluetooth reports that carry speaker sound. Links: DualSenseHID.swift.
final class SpeakerReports {
    static let fullBytes = 60, smallBytes = 29

    private struct Encoder {
        let converter: AVAudioConverter
        let out: AVAudioCompressedBuffer
        let bytes: Int

        init?(from pcm: AVAudioFormat, to opus: AVAudioFormat, bytes: Int) {
            guard let converter = AVAudioConverter(from: pcm, to: opus) else { return nil }
            converter.bitRate = bytes * 800
            converter.bitRateStrategy = AVAudioBitRateStrategy_Constant
            (self.converter, self.bytes) = (converter, bytes)
            out = AVAudioCompressedBuffer(format: opus, packetCapacity: 4, maximumPacketSize: 1500)
        }

        func encode(_ input: AVAudioPCMBuffer) -> [UInt8]? {
            out.byteLength = 0
            out.packetCount = 0
            var fed = false
            var error: NSError?
            converter.convert(to: out, error: &error) { _, status in
                if fed { status.pointee = .noDataNow; return nil }
                fed = true
                status.pointee = .haveData
                return input
            }
            guard error == nil, out.packetCount > 0, let packet = out.packetDescriptions else { return nil }
            let size = min(bytes, Int(packet[0].mDataByteSize))
            let start = out.data.advanced(by: Int(packet[0].mStartOffset)).assumingMemoryBound(to: UInt8.self)
            var frame = Array(UnsafeBufferPointer(start: start, count: size))
            frame += [UInt8](repeating: 0, count: bytes - size)
            return frame
        }
    }

    private let input: AVAudioPCMBuffer
    private let full: Encoder, small: Encoder
    private var frames: [Float] = []
    private var half: Speech?

    init?() {
        guard let pcm = AVAudioFormat(
                commonFormat: .pcmFormatFloat32, sampleRate: 48_000, channels: 2, interleaved: true),
              let opus = opusFormat(framesPerPacket: 480, channels: 2),
              let full = Encoder(from: pcm, to: opus, bytes: Self.fullBytes),
              let small = Encoder(from: pcm, to: opus, bytes: Self.smallBytes),
              let input = AVAudioPCMBuffer(pcmFormat: pcm, frameCapacity: 480)
        else { return nil }
        (self.input, self.full, self.small) = (input, full, small)
    }

    func push(_ stereo: [Float], includeSilence: Bool = false) -> [Speech] {
        frames += stereo
        var speech: [Speech] = []
        while frames.count >= 1024 {
            let block = Array(frames.prefix(1024))
            frames.removeFirst(1024)
            guard includeSilence || block.contains(where: { abs($0) > 0.001 }), let data = input.floatChannelData else { continue }
            for i in 0..<480 {
                let at = Float(i) * 512 / 480, n = Int(at), part = at - Float(n)
                for side in 0..<2 {
                    let a = block[n * 2 + side], b = block[min(n + 1, 511) * 2 + side]
                    data[0][i * 2 + side] = a + (b - a) * part
                }
            }
            input.frameLength = 480
            let a = full.encode(input), b = small.encode(input)
            guard let a, let b else { continue }
            if let first = half {
                speech.append(Speech(full: first.full + a, small: first.small + b))
                half = nil
            } else {
                half = Speech(full: a, small: b)
            }
        }
        return speech
    }

    static func report(_ speech: Speech, index: Int) -> [UInt8] {
        var report = head(id: 0x32, size: 142, index: index)
        put(speech.full, at: 11, into: &report)
        seal(&report)
        return report
    }

    static func report(_ speech: Speech, coils: [UInt8], index: Int) -> [UInt8] {
        var report = head(id: 0x33, size: 206, index: index)
        report[11] = 0xD2
        report[12] = 64
        report.replaceSubrange(13..<141, with: coils)
        put(speech.small, at: 141, into: &report)
        seal(&report)
        return report
    }

    private static func head(id: UInt8, size: Int, index: Int) -> [UInt8] {
        var report = [UInt8](repeating: 0, count: size)
        report[0] = id
        report[1] = UInt8(index & 0x0F) << 4
        report[2] = 0x91
        report[3] = 7
        report[4] = 0xFE
        for i in 5...9 { report[i] = 128 }
        report[10] = UInt8(truncatingIfNeeded: index * 2)
        return report
    }

    private static func put(_ frames: [UInt8], at: Int, into report: inout [UInt8]) {
        report[at] = 0xD3
        report[at + 1] = UInt8(frames.count / 2)
        report.replaceSubrange((at + 2)..<(at + 2 + frames.count), with: frames)
    }

    static func seal(_ report: inout [UInt8]) {
        let end = report.count - 4
        let crc = DualSenseHID.crc32(seed: 0xA2, report[0..<end])
        for i in 0..<4 { report[end + i] = UInt8(truncatingIfNeeded: crc >> (8 * i)) }
    }
}
// End: SpeakerReports

#if os(macOS)
import CoreAudio
import IOKit.hid

// MARK: - BluetoothPad
// One DualSense over Bluetooth: opens it, queues and sends reports. Links: PadHapticDemo.swift,
// DualSenseHID.swift.
final class BluetoothPad {
    private let manager: IOHIDManager
    private let pad: IOHIDDevice
    private let free = (0..<2).map { _ in UnsafeMutablePointer<UInt8>.allocate(capacity: 206) }
    private var queued: Set<UnsafeMutablePointer<UInt8>> = []
    private var stream = CoilStream()
    var pending: Bool { queue.pending }
    private var last = -1.0
    private var queue = PadSendQueue()
    private let speaker = SpeakerReports()
    private var routed = false
    private var sent = 0, errors = 0
    private var bytesSent = 0
    private var sentAt: [UnsafeMutablePointer<UInt8>:Double] = [:]
    func enqueue(_ chunk: [UInt8]) {
        queue.addCoils(chunk, now: ProcessInfo.processInfo.systemUptime)
    }
    private(set) var stats: HapticLinkStats?
    func diagnostics(_ name: String) {
        var info = HapticLinkStats()
        info.backend = name
        info.reportBytes = 142
        info.intervalMs = PadSendQueue.interval * 2000
        stats = info
    }
    func summary(_ seconds: Double, finished: Bool) -> HapticLinkStats {
        var info = stats ?? .init()
        info.seconds = seconds
        info.total = sent
        info.mixedBytes = bytesSent
        info.errors = errors
        info.dropped = queue.dropped
        info.finished = finished
        return info
    }

    static func device(in manager: IOHIDManager, location: UInt32? = nil) -> IOHIDDevice? {
        DualSenseHID.devices(in: manager, at: location).first {
            (IOHIDDeviceGetProperty($0, kIOHIDTransportKey as CFString) as? String)?
                .lowercased().contains("bluetooth") == true
        }
    }

    static var attached: Bool { attached(at: nil) }
    static func attached(at location: UInt32?) -> Bool {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        defer { IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone)) }
        return device(in: manager, location: location) != nil
    }

    init?(location: UInt32? = nil) {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        guard let pad = Self.device(in: manager, location: location) else {
            IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
            return nil
        }
        (self.manager, self.pad) = (manager, pad)
        IOHIDDeviceScheduleWithRunLoop(pad, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)
    }

    func push(coils stereo: [Float], gain: Float, flush: Bool = true) -> Bool {
        var audible = false
        for chunk in stream.push(stereo, gain: gain) {
            queue.addCoils(chunk, now: ProcessInfo.processInfo.systemUptime)
            audible = audible || chunk.contains { $0 != 0 }
        }
        if flush { pump() }
        return audible
    }

    func push(speaker stereo: [Float]) {
        for speech in speaker?.push(stereo) ?? [] { queue.addSpeaker(speech, now: ProcessInfo.processInfo.systemUptime) }
        pump()
    }

    #if DEBUG
    func silentTick(_ tick: Int) {
        let now = ProcessInfo.processInfo.systemUptime
        if tick % 2 == 0 { queue.addCoils(Array(repeating: 0, count: 128), now: now) }
        for speech in speaker?.push(Array(repeating: 0, count: 1024), includeSilence: true) ?? [] {
            queue.addSpeaker(speech, now: now)
        }
        pump()
    }
    #endif

    func pump() {
        while CFRunLoopRunInMode(.defaultMode, 0, true) == .handledSource {}
        let time = ProcessInfo.processInfo.systemUptime
        guard let buffer = free.first(where: { !queued.contains($0) }),
              let report = queue.next(now: time) else { return }
        let speech = report[3] == 7
        if speech && !routed {
            routed = true
            now(DualSenseHID.bluetoothFrame { d, at in d.replaceSubrange(at..<at + 47, with: PadChime.route) })
        } else if !speech && time - last > 0.25 {
            now(DualSenseHID.bluetoothFrame { _, _ in })
            routed = false
        }
        last = time
        submit(report, in: buffer)
    }

    private func now(_ report: [UInt8]) {
        IOHIDDeviceSetReport(pad, kIOHIDReportTypeOutput, CFIndex(report[0]), report, report.count)
    }

    private func submit(_ report: [UInt8], in buffer: UnsafeMutablePointer<UInt8>) {
        buffer.update(from: report, count: report.count)
        queued.insert(buffer)
        if stats != nil {
            let depth = max(queued.count, stats?.maxQueue ?? 0)
            stats?.maxQueue = depth
        }
        sentAt[buffer] = ProcessInfo.processInfo.systemUptime
        let result = IOHIDDeviceSetReportWithCallback(
            pad, kIOHIDReportTypeOutput, CFIndex(report[0]), buffer, report.count, 1,
            { context, result, _, _, _, report, _ in
                guard let context else { return }
                let link = Unmanaged<BluetoothPad>.fromOpaque(context).takeUnretainedValue()
                link.queued.remove(report)
                if let t = link.sentAt.removeValue(forKey: report), result == kIOReturnSuccess {
                    let done = ProcessInfo.processInfo.systemUptime
                    link.stats?.complete(sent:t, done:done, duration: PadSendQueue.interval * 2)
                }
                if result != kIOReturnSuccess { link.errors += 1 }
            }, Unmanaged.passUnretained(self).toOpaque())
        if result != kIOReturnSuccess {
            queued.remove(buffer)
            sentAt.removeValue(forKey: buffer)
            errors += 1
        } else {
            sent += 1
            bytesSent += report.count
        }
    }

    func close() -> Bool {
        let end = Date().addingTimeInterval(1)
        while !queued.isEmpty && Date() < end { CFRunLoopRunInMode(.defaultMode, 0.01, true) }
        log.notice("Bluetooth pad stream: sent \(self.sent) dropped \(self.queue.dropped) errors \(self.errors)")
        IOHIDDeviceUnscheduleFromRunLoop(pad, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        guard queued.isEmpty else { return false }
        free.forEach { $0.deallocate() }
        return true
    }
}

private let log = ClientLog(category: "pad-bluetooth")
// End: BluetoothPad
#endif
