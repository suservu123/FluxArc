#if os(macOS)
import AppKit
import PunktfunkShared
import SwiftUI

struct UpscaleRow: View {
    @AppStorage(DefaultsKey.upscaleQuality) private var raw = UpscaleQuality.off.rawValue
    @AppStorage(DefaultsKey.streamWidth) private var width = 0
    @AppStorage(DefaultsKey.streamHeight) private var height = 0
    @AppStorage(DefaultsKey.streamHz) private var hz = 0
    @AppStorage(DefaultsKey.matchWindow) private var matchWindow = false
    @AppStorage(DefaultsKey.renderScale) private var renderScale = 1.0

    @AppStorage(Upscaler.sharpnessKey) private var sharpness = 0.0
    @AppStorage(Upscaler.key) private var upscaler = Upscaler.metalFX

    private var quality: UpscaleQuality { UpscaleQuality(rawValue: raw) ?? .off }
    private var modelNote: String {
        let rate = hz > 0 ? hz : NSScreen.main?.maximumFramesPerSecond ?? 60
        return rate > 60 ? "At \(rate) Hz it runs the lighter model. Pick 60 Hz for the best picture."
            : "At \(rate) Hz it runs the best model."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Upscaling", selection: $raw) {
                ForEach(UpscaleQuality.allCases, id: \.rawValue) { Text($0.label).tag($0.rawValue) }
            }
            .padRow()
            if quality != .off {
                Picker("Upscaler", selection: $upscaler) {
                    ForEach(Upscaler.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .padRow()
                .padding(.top, 8)
                Text(upscaler == .metalFX
                    ? "Apple's upscaler, the lightest on the GPU. SDR and HDR."
                    : "Cleaner edges, uses more GPU than MetalFX. SDR, 10-bit and HDR. " + modelNote)
                    .font(.caption).foregroundStyle(.secondary)
                Slider(value: $sharpness, in: 0...1) {
                    Text("Sharpness · \(Int((sharpness * 100).rounded()))%")
                }
                .padding(.top, 8)
                Text("Applied after upscaling. 0% turns it off.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if quality != .off && !matchWindow {
                let sizes = dimensions
                HStack(spacing: 14) {
                    resolution("Host stream", sizes.0)
                    Image(systemName: "arrow.right").foregroundStyle(.tint)
                    resolution("Display", sizes.1)
                }.padding(10).background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 12))
            } else {
                Text(quality == .off ? "Use the full stream resolution." :
                     "Host stream = window size ÷ \(quality.factor.formatted(.number.precision(.fractionLength(1))))")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 5)
        .settingBadge("sparkles", .purple)
    }

    private func resolution(_ title: String, _ size: String) -> some View {
        VStack(spacing: 3) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(size).font(.system(.body).weight(.semibold)).monospacedDigit()
        }.frame(maxWidth: .infinity)
    }

    private var dimensions: (String, String) {
        let screen = NSScreen.main
        let scale = screen?.backingScaleFactor ?? 2
        let native = (
            width: Int((screen?.frame.width ?? 1512) * scale),
            height: Int((screen?.frame.height ?? 982) * scale), hz: 60)
        var e = EffectiveSettings(defaults: .standard)
        e.renderScale = renderScale
        e.upscaleFactor = quality.factor
        let out = RenderScale.apply(
            baseWidth: width == 0 ? native.width : width,
            baseHeight: height == 0 ? native.height : height, scale: renderScale, maxDimension: 8192)
        let stream = e.streamMode(native: native)
        return ("\(stream.width) × \(stream.height)", "\(out.width) × \(out.height)")
    }
}

struct LowLatencyRow: View {
    @AppStorage("punktfunk.lowLatency") private var on = true
    @AppStorage("clone.competitive") private var competitive = false

    var body: some View {
        Toggle(isOn: competitive ? .constant(true) : $on) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Low latency mode")
                Text(competitive
                    ? "Held on by Competitive Mode."
                    : "Keeps FluxArc responsive and submits frames earlier on adaptive displays with Competitive pacing and V-Sync off. Applies next session.")
                    .font(.geist(11.5, relativeTo: .footnote)).foregroundStyle(.secondary)
            }
        }
        .disabled(competitive)
        .padding(.vertical, 5)
        .settingBadge("bolt.fill", .orange)
    }
}
#endif
