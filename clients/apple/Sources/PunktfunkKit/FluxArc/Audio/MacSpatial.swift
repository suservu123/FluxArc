#if os(macOS)
import AVFoundation

// MARK: - MacSpatial
// Spatial audio: connects the stream's sound to the Mac's 3D audio mixer.
enum MacSpatial {
    static func connect(_ source: AVAudioSourceNode, format: AVAudioFormat,
                        engine: AVAudioEngine, outputChannels: AVAudioChannelCount) -> Bool {
        guard outputChannels == 2, [2, 6, 8].contains(format.channelCount),
              format.sampleRate == 48_000 || format.sampleRate == 44_100,
              let stereo = AVAudioFormat(standardFormatWithSampleRate: format.sampleRate, channels: 2)
        else { return false }
        let space = AVAudioEnvironmentNode()
        engine.attach(space)
        engine.connect(space, to: engine.mainMixerNode, format: stereo)
        guard space.applicableRenderingAlgorithms.contains(NSNumber(value: AVAudio3DMixingRenderingAlgorithm.HRTF.rawValue)) else {
            engine.detach(space)
            return false
        }
        space.outputType = .headphones
        space.reverbParameters.enable = false
        engine.connect(source, to: space, format: format)
        source.sourceMode = .ambienceBed
        source.renderingAlgorithm = .HRTF
        return true
    }
}
// End: MacSpatial
#endif
