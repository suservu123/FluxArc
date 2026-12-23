// The game's DualSense speaker and voice-coil haptics on a wired pad. The host sends two stereo
// Opus streams (0xD1); macOS shows a USB DualSense as a four-channel output, speaker on 0/1 and
// coils on 2/3. A Bluetooth pad has no audio device, so none is declared for it.

import AVFoundation
import os

/// Two stereo FIFOs feeding the pad's four channels. A lane holds back until it has `prefill`
/// frames, and again after it runs dry, so network jitter reads as one gap and not as crackle.
struct PadMixer {
    static let prefill = 960 // 20 ms at 48 kHz
    static let capacity = 4800 // a stalled output drops the oldest
    private var lanes: [[Float]] = [[], []] // 0 haptics, 1 speaker (the wire kinds)
    private var playing = [false, false]

    mutating func push(kind: Int, _ stereo: [Float]) {
        guard lanes.indices.contains(kind) else { return }
        lanes[kind] += stereo
        let over = lanes[kind].count - Self.capacity * 2
        if over > 0 { lanes[kind].removeFirst(over) }
    }

    /// Fill four non-interleaved channels; the caller has zeroed them.
    mutating func render(_ out: [UnsafeMutablePointer<Float>], frames: Int, gain: [Float]) {
        for kind in 0..<2 {
            if lanes[kind].count >= Self.prefill * 2 { playing[kind] = true }
            guard playing[kind] else { continue }
            let have = min(frames, lanes[kind].count / 2)
            let first = kind == 0 ? 2 : 0
            for i in 0..<have {
                out[first][i] = lanes[kind][i * 2] * gain[kind]
                out[first + 1][i] = lanes[kind][i * 2 + 1] * gain[kind]
            }
            lanes[kind].removeFirst(have * 2)
            if have < frames { playing[kind] = false }
        }
    }
}

/// One Opus stream to interleaved stereo float at 48 kHz.
final class PadOpusDecoder {
    private let input: AVAudioFormat
    private let output: AVAudioFormat
    private let converter: AVAudioConverter
    private let frames: UInt32

    init?(framesPerPacket: UInt32) {
        guard let input = opusFormat(framesPerPacket: framesPerPacket, channels: 2),
              let output = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 48_000, channels: 2, interleaved: true),
              let converter = AVAudioConverter(from: input, to: output)
        else { return nil }
        (self.input, self.output, self.converter, frames) = (input, output, converter, framesPerPacket)
    }

    func decode(_ packet: [UInt8]) -> [Float] {
        guard !packet.isEmpty,
              let out = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: frames * 4)
        else { return [] }
        let compressed = AVAudioCompressedBuffer(format: input, packetCapacity: 1, maximumPacketSize: packet.count)
        packet.withUnsafeBytes { compressed.data.copyMemory(from: $0.baseAddress!, byteCount: packet.count) }
        compressed.byteLength = UInt32(packet.count)
        compressed.packetCount = 1
        compressed.packetDescriptions?.pointee = AudioStreamPacketDescription(
            mStartOffset: 0, mVariableFramesInPacket: 0, mDataByteSize: UInt32(packet.count))
        var given = false
        var error: NSError?
        converter.convert(to: out, error: &error) { _, status in
            if given { status.pointee = .noDataNow; return nil }
            given = true
            status.pointee = .haveData
            return compressed
        }
        guard error == nil, let data = out.floatChannelData else { return [] }
        return Array(UnsafeBufferPointer(start: data[0], count: Int(out.frameLength) * 2))
    }
}

#if os(macOS)
import CoreAudio
import IOKit.hid

public final class PadAudioPlayer: @unchecked Sendable {
    /// Standing by: the pad stays quiet. shortcut: one flag for every window; make it per session
    /// if two streams ever share a Mac.
    public nonisolated(unsafe) static var muted = false

    private let connection: PunktfunkConnection
    private let lock = NSLock()
    private var mixer = PadMixer()
    private var gain: [Float] = [1, 1]
    private var hapticsAt = Date.distantPast
    private var engine: AVAudioEngine?
    private var opened = Date.distantPast
    private let stopFlag = StopFlag()
    private let done = DispatchSemaphore(value: 0)
    private var started = false

    init(connection: PunktfunkConnection) { self.connection = connection }

    /// Haptics arrived just now: wire rumble must stand down, or it takes the coils back.
    var hapticsLive: Bool {
        lock.lock(); defer { lock.unlock() }
        return Date().timeIntervalSince(hapticsAt) < 0.25
    }

    func start() {
        guard !started else { return }
        started = true
        Self.muted = false
        let thread = Thread { [self] in
            let decoders = [PadOpusDecoder(framesPerPacket: 240), PadOpusDecoder(framesPerPacket: 480)]
            while !stopFlag.isStopped {
                let alive = autoreleasepool { () -> Bool in
                    do {
                        guard let frame = try connection.nextPadAudio(timeoutMs: 20) else { return true }
                        let kind = Int(frame.kind)
                        guard decoders.indices.contains(kind), let decoder = decoders[kind] else { return true }
                        play(kind: kind, decoder.decode(frame.data))
                        return true
                    } catch { return false }
                }
                if !alive { break }
            }
            engine?.stop()
            engine = nil
            done.signal()
        }
        thread.name = "punktfunk-pad-audio"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    func stop() {
        stopFlag.stop()
        if started { done.wait(); started = false }
    }

    private func play(kind: Int, _ pcm: [Float]) {
        guard !pcm.isEmpty, !Self.muted else { return }
        // A pad plugged in or replaced mid-stream is picked up here, at most every 2 s.
        if engine?.isRunning != true {
            guard Date().timeIntervalSince(opened) > 2 else { return }
            opened = Date()
            open()
        }
        let defaults = UserDefaults.standard
        let rumbleOff = defaults.object(forKey: DefaultsKey.padRumble) as? Bool == false
        let strength = (defaults.object(forKey: DefaultsKey.padRumbleStrength) as? Double).map { Float($0) } ?? 1
        let wake = kind == 0 && !rumbleOff && !hapticsLive
        lock.lock()
        gain = [rumbleOff ? 0 : min(strength, 1.5), 1]
        if kind == 0, !rumbleOff { hapticsAt = Date() }
        mixer.push(kind: kind, pcm)
        lock.unlock()
        // A rumble before this left the pad in motor emulation; a report with no flags selects the coils.
        if wake { Self.send([UInt8](repeating: 0, count: 47)) }
    }

    private func open() {
        engine?.stop()
        engine = nil
        guard let device = Self.outputDevice() else { return }
        let engine = AVAudioEngine()
        var id = device
        guard let unit = engine.outputNode.audioUnit,
              AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0,
                                   &id, UInt32(MemoryLayout<AudioDeviceID>.size)) == noErr,
              let layout = AVAudioChannelLayout(layoutTag: kAudioChannelLayoutTag_DiscreteInOrder | 4)
        else { return }
        let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channelLayout: layout)
        let source = AVAudioSourceNode(format: format) { [weak self] _, _, frames, list in
            let buffers = UnsafeMutableAudioBufferListPointer(list)
            for buffer in buffers { memset(buffer.mData, 0, Int(buffer.mDataByteSize)) }
            guard let self, buffers.count == 4 else { return noErr }
            let channels = buffers.compactMap { $0.mData?.assumingMemoryBound(to: Float.self) }
            self.lock.lock()
            self.mixer.render(channels, frames: Int(frames), gain: self.gain)
            self.lock.unlock()
            return noErr
        }
        engine.attach(source)
        engine.connect(source, to: engine.outputNode, format: format)
        do {
            try engine.start()
        } catch {
            log.error("pad audio: the DualSense output did not start: \(error.localizedDescription, privacy: .public)")
            return
        }
        self.engine = engine
        // The speaker is silent until the pad's output path points at it (as the Linux client does):
        // volume 0x64, path 0x20, preamp 2.
        var speaker = [UInt8](repeating: 0, count: 47)
        speaker[0] = 0xA0; speaker[1] = 0x80; speaker[5] = 0x64; speaker[7] = 0x20; speaker[37] = 0x02
        Self.send(speaker)
        log.info("pad audio: playing on the wired DualSense")
    }

    /// A USB output report 0x02 to the wired DualSense.
    private static func send(_ payload: [UInt8]) {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatchingMultiple(manager, DualSenseHID.productMatches as CFArray)
        guard IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else { return }
        defer { IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone)) }
        let report = [0x02] + payload
        for device in IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> ?? [] {
            let transport = IOHIDDeviceGetProperty(device, kIOHIDTransportKey as CFString) as? String
            if transport?.lowercased().contains("usb") == true {
                _ = IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, 0x02, report, report.count)
            }
        }
    }

    /// The wired DualSense's audio output: four channels under a controller's name.
    public static func outputDevice() -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return nil }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else { return nil }
        return ids.first { id in
            var name: Unmanaged<CFString>?
            var nameSize = UInt32(MemoryLayout<CFString?>.size)
            var nameAddress = address
            nameAddress.mSelector = kAudioObjectPropertyName
            guard AudioObjectGetPropertyData(id, &nameAddress, 0, nil, &nameSize, &name) == noErr,
                  let title = name?.takeRetainedValue() as String?,
                  title.contains("DualSense") || title == "Wireless Controller"
            else { return false }
            var config = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyStreamConfiguration, mScope: kAudioDevicePropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMain)
            var bytes: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(id, &config, 0, nil, &bytes) == noErr, bytes > 0 else { return false }
            let raw = UnsafeMutableRawPointer.allocate(byteCount: Int(bytes), alignment: MemoryLayout<AudioBufferList>.alignment)
            defer { raw.deallocate() }
            guard AudioObjectGetPropertyData(id, &config, 0, nil, &bytes, raw) == noErr else { return false }
            let list = UnsafeMutableAudioBufferListPointer(raw.assumingMemoryBound(to: AudioBufferList.self))
            return list.reduce(0) { $0 + Int($1.mNumberChannels) } == 4
        }
    }
}

private let log = Logger(subsystem: "io.unom.punktfunk", category: "pad-audio")
#endif
