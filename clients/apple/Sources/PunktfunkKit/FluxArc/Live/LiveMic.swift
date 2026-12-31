#if os(macOS)
import AVFoundation

// MARK: - LiveMic
// Microphone capture for the broadcast.
final class LiveMic {
    private let engine = AVAudioEngine()

    init?(clean: Bool, deliver: @escaping @Sendable ([Float]) -> Void) {
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else { return nil }
        let input = engine.inputNode
        if clean {
            try? input.setVoiceProcessingEnabled(true)
            if #available(macOS 14, *) {
                input.voiceProcessingOtherAudioDuckingConfiguration = .init(
                    enableAdvancedDucking: false, duckingLevel: .min)
            }
        }
        let native = input.outputFormat(forBus: 0)
        guard native.sampleRate > 0,
            let mono = AVAudioFormat(standardFormatWithSampleRate: native.sampleRate, channels: 1),
            let wire = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1),
            let converter = AVAudioConverter(from: mono, to: wire)
        else { return nil }
        input.installTap(onBus: 0, bufferSize: 1024, format: native) { buffer, _ in
            let frames = Int(buffer.frameLength)
            guard frames > 0, let channels = buffer.floatChannelData,
                let first = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: buffer.frameLength),
                let out = AVAudioPCMBuffer(
                    pcmFormat: wire,
                    frameCapacity: AVAudioFrameCount(Double(frames) * 48_000 / native.sampleRate) + 32)
            else { return }
            first.frameLength = buffer.frameLength
            first.floatChannelData![0].update(from: channels[0], count: frames)
            var fed = false
            converter.convert(to: out, error: nil) { _, status in
                status.pointee = fed ? .noDataNow : .haveData
                if fed { return nil }
                fed = true
                return first
            }
            deliver(Array(UnsafeBufferPointer(start: out.floatChannelData![0], count: Int(out.frameLength))))
        }
        do { try engine.start() } catch { return nil }
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
    }
}
// End: LiveMic
#endif
