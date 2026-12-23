#if os(macOS)
import CoreWLAN
import IOKit.hid
import PunktfunkKit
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

    /// The level bubble keeps its room while MetalFX is off, so nothing in the toolbar is resized:
    /// only the glass moves, and it flows out of the main pill like a drop.
    var body: some View {
        buttons
            .frame(height: 36)
            .background(alignment: .leading) { glass }
            .animation(.spring(response: 0.55, dampingFraction: 0.68), value: metalFX)
    }

    @ViewBuilder private var glass: some View {
        if #available(macOS 26, *) {
            GlassEffectContainer(spacing: 16) {
                ZStack(alignment: .leading) {
                    Color.clear.frame(width: 162, height: 36)
                        .glassEffect(.regular, in: Capsule())
                    // Off: a small bead resting inside the main pill, merged with it.
                    Color.clear.frame(width: metalFX ? 86 : 30, height: metalFX ? 36 : 24)
                        .glassEffect(.regular, in: Capsule())
                        .offset(x: metalFX ? 166 : 128)
                }
                .frame(width: 252, alignment: .leading)
            }
        }
    }

    private var buttons: some View {
        DropBar {
            TimelineView(.periodic(from: .now, by: 3)) { _ in wifi }
                .dropItem("wifi")
            Button {
                let tags = SettingsOptions.codecs(current: codec).map(\.tag)
                codec = tags[((tags.firstIndex(of: codec) ?? -1) + 1) % tags.count]
            } label: {
                Text(codecName)
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .frame(width: 52, height: 32)
                    .contentShape(Rectangle())
            }
            .help("Video codec — click for the next one")
            .dropItem("codec", width: 52)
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
                    .frame(width: 66, height: 32)
                    .contentShape(Rectangle())
            }
            .disabled(competitive)
            .help(competitive ? "Competitive Mode keeps MetalFX off" : "MetalFX upscaling")
            .accessibilityValue(metalFX ? "On" : "Off")
            .dropItem("metalfx", width: 66)
            Color.clear.frame(width: 8, height: 1)
            Button {
                let levels = UpscaleQuality.allCases.filter { $0 != .off }
                let now = UpscaleQuality(rawValue: upscale) ?? .quality
                withAnimation(.snappy) {
                    upscale = levels[((levels.firstIndex(of: now) ?? -1) + 1) % levels.count].rawValue
                }
            } label: {
                Text(levelName)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
                    .frame(width: 82, height: 32)
                    .contentShape(Rectangle())
            }
            .help("\(UpscaleQuality(rawValue: upscale)?.label ?? "") — click for the next level")
            .dropItem("level", width: 82)
            .opacity(metalFX ? 1 : 0)
            .blur(radius: metalFX ? 0 : 5)
            .offset(x: metalFX ? 0 : -48)
            .allowsHitTesting(metalFX)
            .accessibilityHidden(!metalFX)
        }
    }

    private var levelName: String {
        switch UpscaleQuality(rawValue: metalFX ? upscale : lastLevel) ?? .quality {
        case .off: ""
        case .ultraQuality: "ULTRA"
        case .quality: "QUALITY"
        case .balanced: "BALANCED"
        case .performance: "PERF"
        }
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

/// One entry per connected controller: what it is, how it is connected and its battery.
/// It pops in as a bead when a pad is picked up, then opens; a click shows the pad's settings.
struct PadStatusBar: View {
    @ObservedObject private var pads = GamepadManager.shared
    @State private var links: [String: String] = [:]
    @State private var popped = false
    @State private var opened = false
    @State private var chosen: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var width: CGFloat { CGFloat(min(pads.controllers.count, 4)) * 96 + 8 }

    var body: some View {
        buttons
            .opacity(opened ? 1 : 0)
            .frame(width: width, height: 36)
            .overlay(alignment: .leading) {
                if !opened, let pad = pads.controllers.first {
                    icon(pad).frame(width: 36, height: 36).allowsHitTesting(false)
                }
            }
            .background(alignment: .leading) { glass }
            .scaleEffect(popped ? 1 : 0.3, anchor: .leading)
            .opacity(popped ? 1 : 0)
            .task {
                if reduceMotion {
                    popped = true
                    opened = true
                    return
                }
                withAnimation(.spring(response: 0.38, dampingFraction: 0.45)) { popped = true }
                try? await Task.sleep(for: .milliseconds(420))
                withAnimation(.spring(response: 0.5, dampingFraction: 0.72)) { opened = true }
            }
    }

    @ViewBuilder private var glass: some View {
        let shape = Color.clear.frame(width: opened ? width : 36, height: 36)
        if #available(macOS 26, *) {
            shape.glassEffect(.regular, in: Capsule())
        } else {
            shape.background(.regularMaterial, in: Capsule())
        }
    }

    private var buttons: some View {
        DropBar {
            ForEach(pads.controllers.prefix(4)) { pad in
                let link = links[pad.id]
                Button { chosen = chosen == pad.id ? nil : pad.id } label: {
                    HStack(spacing: 4) {
                        icon(pad)
                        if let link {
                            Image(systemName: link == "USB" ? "cable.connector" : "dot.radiowaves.left.and.right")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                        if let level = pad.batteryLevel {
                            Text("\(Int((level * 100).rounded()))%\(pad.isCharging ? "⚡︎" : "")")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(level <= 0.15 && !pad.isCharging ? Color.red : .primary)
                        }
                    }
                    // A plain HStack: DropBar's icon-only label style must not eat the text.
                    .frame(width: 96, height: 32)
                    .contentShape(Rectangle())
                }
                .help([pad.name, link].compactMap { $0 }.joined(separator: " · "))
                .popover(isPresented: Binding(
                    get: { chosen == pad.id }, set: { if !$0 { chosen = nil } })
                ) {
                    PadQuickSettings(pad: pad)
                }
                .dropItem(pad.id, width: 96)
            }
        }
        // The notifications only fire on connect and disconnect: re-read battery and link.
        .task {
            while !Task.isCancelled {
                pads.refresh()
                links = Dictionary(
                    pads.controllers.compactMap { pad in PadLink.of(pad.name).map { (pad.id, $0) } },
                    uniquingKeysWith: { first, _ in first })
                try? await Task.sleep(for: .seconds(10))
            }
        }
    }

    @ViewBuilder private func icon(_ pad: GamepadManager.DiscoveredController) -> some View {
        let tag: String? = pad.name.lowercased().contains("steam") ? "Steam"
            : pad.kind == .switchPro || pad.kind == .joyConPair ? "Switch" : nil
        if pad.hasTouchpadAndMotion {
            Image(systemName: "playstation.logo")
        } else if pad.kind == .xboxOne {
            Image(systemName: "xbox.logo")
        } else {
            Image(systemName: "gamecontroller.fill")
            if let tag { Text(tag).font(.system(size: 10, weight: .bold, design: .rounded)) }
        }
    }
}

/// The basics for one pad. The values are shared by every pad and applied by the stream.
private struct PadQuickSettings: View {
    let pad: GamepadManager.DiscoveredController
    @AppStorage(DefaultsKey.padRumble) private var rumble = SettingDefault.padRumble
    @AppStorage(DefaultsKey.padRumbleStrength) private var rumbleStrength = 1.0
    @AppStorage(DefaultsKey.padTriggerStrength) private var triggerStrength = 1.0
    @StateObject private var tester = ControllerTester()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(pad.name).font(.headline)
            Toggle("Rumble", isOn: $rumble).toggleStyle(.switch)
            PadStrengthRow(title: "Rumble strength", value: $rumbleStrength, range: 0.25...1.5)
                .disabled(!rumble)
            Button("Test rumble", action: testRumble).disabled(!rumble || !pad.hasHaptics)
            if pad.hasAdaptiveTriggers {
                Divider()
                PadStrengthRow(title: "Trigger strength", value: $triggerStrength, range: 0...1.5)
                Text(triggerStrength == 0 ? "Adaptive triggers off" : "Pull R2 to feel it")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(width: 260)
        .onAppear {
            tester.target(pad.controller)
            preview()
        }
        .onChange(of: triggerStrength) { preview() }
        .onDisappear { tester.stop() }
    }

    private func preview() {
        guard pad.hasAdaptiveTriggers else { return }
        tester.applyTrigger(
            DualSenseTriggerEffect.feedback(start: 0.2, strength: 0.6).scaled(Float(triggerStrength)),
            right: true)
    }

    private func testRumble() {
        let level = Float(0.6 * rumbleStrength)
        tester.rumble(low: level, high: level)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            tester.rumble(low: 0, high: 0)
        }
    }
}

/// How a pad is plugged in. GameController does not say, so ask IOKit for the HID device of the
/// same name; with no name match, a lone gamepad is taken to be the one.
private enum PadLink {
    static func of(_ name: String) -> String? {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatchingMultiple(manager, [
            [kIOHIDDeviceUsagePageKey: kHIDPage_GenericDesktop, kIOHIDDeviceUsageKey: kHIDUsage_GD_GamePad],
            [kIOHIDDeviceUsagePageKey: kHIDPage_GenericDesktop, kIOHIDDeviceUsageKey: kHIDUsage_GD_Joystick],
        ] as CFArray)
        let devices = (IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>) ?? []
        let named = devices.first {
            let product = IOHIDDeviceGetProperty($0, kIOHIDProductKey as CFString) as? String ?? ""
            return !product.isEmpty && (name.contains(product) || product.contains(name))
        }
        guard let device = named ?? (devices.count == 1 ? devices.first : nil),
              let transport = IOHIDDeviceGetProperty(device, kIOHIDTransportKey as CFString) as? String
        else { return nil }
        return transport.lowercased().contains("bluetooth") ? "Bluetooth" : transport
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
