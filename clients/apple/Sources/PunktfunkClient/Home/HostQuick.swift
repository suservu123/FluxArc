#if os(macOS)
import CoreWLAN
import PunktfunkShared
import SwiftUI

/// The toolbar pill: Wi-Fi signal, the codec (click for the next one) and the MetalFX switch.
struct StreamQuickBar: View {
    @AppStorage(DefaultsKey.codec) private var codec = SettingDefault.codec
    @AppStorage(DefaultsKey.upscaleQuality) private var upscale = UpscaleQuality.off.rawValue
    /// The level the switch comes back on with.
    @AppStorage("fluxarc.upscaleLast") private var lastLevel = UpscaleQuality.quality.rawValue
    @AppStorage("clone.competitive") private var competitive = false

    private var metalFX: Bool { !competitive && upscale != UpscaleQuality.off.rawValue }

    var body: some View {
        HStack(spacing: 10) {
            TimelineView(.periodic(from: .now, by: 3)) { _ in wifi }
            Button {
                let tags = SettingsOptions.codecs(current: codec).map(\.tag)
                codec = tags[((tags.firstIndex(of: codec) ?? -1) + 1) % tags.count]
            } label: {
                Text(codecName)
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .frame(minWidth: 46, minHeight: 28)
                    .contentShape(Rectangle())
            }
            .help("Video codec — click for the next one")
            Button {
                if metalFX {
                    lastLevel = upscale
                    upscale = UpscaleQuality.off.rawValue
                } else {
                    upscale = lastLevel
                }
            } label: {
                Text("MetalFX")
                    .font(.system(size: 13, weight: metalFX ? .black : .regular, design: .rounded))
                    .foregroundStyle(metalFX ? Color.cyan : .secondary)
                    .shadow(color: metalFX ? .cyan.opacity(0.8) : .clear, radius: 5)
                    .frame(minWidth: 62, minHeight: 28)
                    .contentShape(Rectangle())
            }
            .disabled(competitive)
            .help(competitive ? "Competitive Mode keeps MetalFX off" : "MetalFX upscaling")
            .accessibilityValue(metalFX ? "On" : "Off")
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
    }

    private var wifi: some View {
        let interface = CWWiFiClient.shared().interface()
        let signal = interface?.rssiValue() ?? 0
        let on = interface?.powerOn() == true && signal != 0
        let tint: Color = !on ? .gray : signal >= -55 ? .green : signal >= -70 ? .yellow : .red
        return Image(systemName: on ? "wifi" : "wifi.slash")
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(tint)
            .help(on ? "Wi-Fi \(signal) dBm · \(Int(interface?.transmitRate() ?? 0)) Mbit/s" : "Wi-Fi not connected")
            .accessibilityLabel(on ? "Wi-Fi \(signal) dBm" : "Wi-Fi not connected")
    }

    private var codecName: String {
        ["auto": "AUTO", "hevc": "HEVC", "h264": "H.264", "av1": "AV1", "pyrowave": "PYRO"][codec]
            ?? codec.uppercased()
    }
}

/// The small power icons on a host card, above Connect.
struct HostPowerPill: View {
    /// The same actions the card's menu runs, so confirmation and results behave the same.
    let actions: HostActions

    var body: some View {
        HStack(spacing: 4) {
            if let wake = actions.wake { button("Wake", "power", .green, wake) }
            ForEach([("power.sleep", "Sleep", "powersleep"), ("power.reboot", "Restart", "restart"),
                     ("power.shutdown", "Shut Down", "power")], id: \.0) { id, title, symbol in
                let action = actions.power.first { $0.id == id && $0.available }
                button(title, symbol, id == "power.sleep" ? .indigo : .red,
                       action.map { offered in { actions.runPower(offered) } })
            }
        }
        .padding(3)
        .background(.black.opacity(0.35), in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 0.5))
    }

    /// Greyed while the host does not offer the action (offline, or not allowed).
    private func button(_ title: String, _ symbol: String, _ tint: Color, _ run: (() -> Void)?) -> some View {
        Button { run?() } label: {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(run == nil ? Color.gray : tint)
                .frame(width: 22, height: 22)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(run == nil)
        .help(title)
        .accessibilityLabel(title)
    }
}
#endif
