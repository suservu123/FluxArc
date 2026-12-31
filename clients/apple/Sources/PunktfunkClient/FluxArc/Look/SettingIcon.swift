import SwiftUI

// MARK: - SettingIcon
// Icons and badges of Settings rows.
struct SettingIcon {
    let symbol: String
    let tint: Color

    static let neutral = SettingIcon(symbol: "gearshape.fill", tint: Color(red: 0.42, green: 0.47, blue: 0.62))

    static func forFields(_ fields: [String]) -> SettingIcon {
        for f in fields { if let i = table[f] { return i } }
        return .neutral
    }

    private static let table: [String: SettingIcon] = [
        "video_fit": .init(symbol: "aspectratio", tint: .blue),
        "screens": .init(symbol: "display.2", tint: .blue),
        "render_scale": .init(symbol: "arrow.up.left.and.arrow.down.right", tint: .teal),
        "resolution": .init(symbol: "display", tint: .blue),
        "refresh_hz": .init(symbol: "gauge.with.dots.needle.67percent", tint: .orange),
        "vsync": .init(symbol: "display", tint: .teal),
        "allow_vrr": .init(symbol: "waveform.path.ecg", tint: .teal),
        "hdr_enabled": .init(symbol: "sun.max.fill", tint: .orange),
        "ten_bit_sdr": .init(symbol: "paintpalette.fill", tint: .purple),
        "enable_444": .init(symbol: "camera.filters", tint: .purple),
        "codec": .init(symbol: "film.fill", tint: .pink),
        "bitrate_kbps": .init(symbol: "speedometer", tint: .orange),
        "pyrowave_bpp": .init(symbol: "waveform", tint: .purple),
        "present_priority": .init(symbol: "bolt.fill", tint: .orange),
        "smooth_buffer": .init(symbol: "waveform.path", tint: .teal),
        "compositor": .init(symbol: "rectangle.on.rectangle", tint: .gray),
        "fullscreen_on_stream": .init(symbol: "arrow.up.left.and.arrow.down.right", tint: .blue),
        "stats_verbosity": .init(symbol: "chart.xyaxis.line", tint: .indigo),
        "mouse_mode": .init(symbol: "cursorarrow.motionlines", tint: .blue),
        "inhibit_shortcuts": .init(symbol: "command", tint: .gray),
        "overlay_actions": .init(symbol: "square.grid.2x2.fill", tint: .indigo),
        "shortcuts": .init(symbol: "keyboard.fill", tint: .gray),
        "modifier_layout": .init(symbol: "option", tint: .gray),
        "invert_scroll": .init(symbol: "arrow.up.arrow.down", tint: .teal),
        "touch_mode": .init(symbol: "hand.point.up.left.fill", tint: .pink),
        "audio_channels": .init(symbol: "speaker.wave.3.fill", tint: .blue),
        "audio_format": .init(symbol: "speaker.wave.2", tint: .blue),
        "audio_output": .init(symbol: "speaker.wave.2", tint: .blue),
        "echo_cancel": .init(symbol: "waveform.and.mic", tint: .green),
        "mic_enabled": .init(symbol: "mic.fill", tint: .red),
        "gamepad": .init(symbol: "gamecontroller.fill", tint: .green),
        "gamepad_forwarding": .init(symbol: "gamecontroller.fill", tint: .green),
        "system_buttons": .init(symbol: "button.programmable", tint: .gray),
        "guide_gesture": .init(symbol: "hand.tap.fill", tint: .gray),
    ]
}

#if os(macOS)
struct SettingIconBadge: View {
    let icon: SettingIcon
    private let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)

    var body: some View {
        Image(systemName: icon.symbol)
            .font(.system(size: 14.5, weight: .semibold))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(
                shape.fill(LinearGradient(
                    colors: [icon.tint, icon.tint.opacity(0.72)],
                    startPoint: .top, endPoint: .bottom)))
            .overlay(
                shape.fill(LinearGradient(
                    colors: [.white.opacity(0.30), .white.opacity(0)],
                    startPoint: .top, endPoint: .center)))
            .overlay(shape.strokeBorder(.white.opacity(0.22), lineWidth: 0.6))
            .accessibilityHidden(true)
    }
}

extension View {
    func settingBadge(_ symbol: String, _ tint: Color) -> some View {
        HStack(alignment: .top, spacing: 13) {
            SettingIconBadge(icon: SettingIcon(symbol: symbol, tint: tint)).padding(.top, 2)
            self.frame(maxWidth: .infinity, minHeight: 32, alignment: .leading).padRow()
        }
    }
}
#endif

#if os(macOS)
extension View {
    func settingNote() -> some View {
        font(.geist(12.5, relativeTo: .footnote)).foregroundStyle(.white.opacity(0.72))
            .fixedSize(horizontal: false, vertical: true)
    }

    func foldLabel(_ open: Binding<Bool>) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { withAnimation { open.wrappedValue.toggle() } }
            .padStop(radius: 8)
    }
}
// End: SettingIcon
#endif
