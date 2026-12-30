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
    private func fits(_ choice: Upscaler) -> Bool { choice.fitsHere(width: width, height: height, hz: hz) }
    private func note(_ choice: Upscaler) -> String {
        switch choice {
        case .metalFX: "Apple's upscaler, the lightest on the GPU. SDR and HDR."
        case .anime4K: "The best model: cleanest edges, uses the most GPU. SDR, 10-bit and HDR."
        case .anime4KS: "The lighter model, for high refresh rates. SDR, 10-bit and HDR."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Upscaling", selection: $raw) {
                ForEach(UpscaleQuality.allCases, id: \.rawValue) { Text($0.label).tag($0.rawValue) }
            }
            .padRow()
            if quality != .off {
                let shown = fits(upscaler) ? upscaler : .metalFX
                Picker("Upscaler", selection: Binding(get: { shown }, set: { if fits($0) { upscaler = $0 } })) {
                    ForEach(Upscaler.allCases, id: \.self) {
                        Text($0.label(fits: fits($0))).tag($0).selectionDisabled(!fits($0))
                    }
                }
                .padRow()
                .padding(.top, 8)
                Text(note(shown))
                    .font(.caption).foregroundStyle(.secondary)
                if !fits(.anime4K) {
                    Text("Anime4K is locked at 4K above 60 Hz. Set Refresh rate to 60 Hz to use it, or pick Anime4K S.")
                        .font(.caption).foregroundStyle(.secondary)
                }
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
        var e = EffectiveSettings(defaults: .standard)
        e.renderScale = renderScale
        e.upscaleFactor = quality.factor
        let out = Upscaler.outputSize(width: width, height: height)
        let stream = e.streamMode(native: Upscaler.screenSize)
        return ("\(stream.width) × \(stream.height)", "\(out.width) × \(out.height)")
    }
}

@MainActor
extension Upscaler {
    static var screenSize: (width: Int, height: Int, hz: Int) {
        let screen = NSScreen.main
        let scale = screen?.backingScaleFactor ?? 2
        return (Int((screen?.frame.width ?? 1512) * scale), Int((screen?.frame.height ?? 982) * scale), 60)
    }

    static func outputSize(width: Int, height: Int) -> (width: Int, height: Int) {
        let defaults = UserDefaults.standard
        let fixed = !defaults.bool(forKey: DefaultsKey.matchWindow)
        let out = RenderScale.apply(
            baseWidth: fixed && width > 0 ? width : screenSize.width,
            baseHeight: fixed && height > 0 ? height : screenSize.height,
            scale: defaults.object(forKey: DefaultsKey.renderScale) as? Double ?? 1, maxDimension: 8192)
        return (Int(out.width), Int(out.height))
    }

    func fitsHere(width: Int? = nil, height: Int? = nil, hz: Int? = nil) -> Bool {
        let defaults = UserDefaults.standard
        let out = Self.outputSize(width: width ?? defaults.integer(forKey: DefaultsKey.streamWidth),
                                  height: height ?? defaults.integer(forKey: DefaultsKey.streamHeight))
        let rate = hz ?? defaults.integer(forKey: DefaultsKey.streamHz)
        return fits(width: out.width, height: out.height,
                    hz: Double(rate > 0 ? rate : NSScreen.main?.maximumFramesPerSecond ?? 60))
    }

    func label(fits: Bool) -> String { fits ? label : "\(label) (60 Hz only at 4K)" }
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
