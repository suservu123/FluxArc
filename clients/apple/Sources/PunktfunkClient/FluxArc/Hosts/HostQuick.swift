#if os(macOS)
import CoreWLAN
import IOKit.hid
import PunktfunkKit
import PunktfunkShared
import SwiftUI

// MARK: - StreamQuickMenu
// Quick stream settings on a host card. Links: UpscaleQuality.swift, DefaultsKeys.swift,
// SettingsOptions.swift.
struct StreamQuickMenu: View {
    @AppStorage(DefaultsKey.codec) private var codec = SettingDefault.codec
    @AppStorage(DefaultsKey.upscaleQuality) private var upscale = UpscaleQuality.off.rawValue
    // Link: "clone.competitive" is also used in DisplaySleepGuard.swift, SessionPolicy.swift, SettingsView.swift.
    @AppStorage("clone.competitive") private var competitive = false
    @AppStorage(Upscaler.key) private var upscaler = Upscaler.metalFX
    @State private var wifi = Wifi.off

    private enum Wifi {
        case strong, fair, weak, off

        var title: String {
            switch self {
            case .strong: String(localized: L10n.appleFluxWifiStrong)
            case .fair: String(localized: L10n.appleFluxWifiFair)
            case .weak: String(localized: L10n.appleFluxWifiWeak)
            case .off: String(localized: L10n.appleFluxWifiNone)
            }
        }

        static var now: Wifi {
            let interface = CWWiFiClient.shared().interface()
            let signal = interface?.rssiValue() ?? 0
            guard interface?.powerOn() == true, signal != 0 else { return .off }
            return signal >= -55 ? .strong : signal >= -70 ? .fair : .weak
        }
    }

    var body: some View {
        Menu {
            Section(wifi.title) {
                Picker(L10n.appleFluxVideoCodec, selection: $codec) {
                    ForEach(SettingsOptions.codecs(current: codec), id: \.tag) { Text($0.label).tag($0.tag) }
                }
                Picker(L10n.appleFluxUpscaling, selection: Binding(
                    get: { (UpscaleQuality(rawValue: upscale) ?? .off).rawValue }, set: { upscale = $0 })) {
                    ForEach(UpscaleQuality.allCases, id: \.rawValue) { Text(Self.name($0)).tag($0.rawValue) }
                }
                .disabled(competitive)
                Picker(L10n.appleFluxUpscaler, selection: Binding(
                    get: { upscaler.fitsHere() ? upscaler : .metalFX },
                    set: { if $0.fitsHere() { upscaler = $0 } })) {
                    ForEach(Upscaler.allCases, id: \.self) {
                        Text($0.label(fits: $0.fitsHere())).tag($0).selectionDisabled(!$0.fitsHere())
                    }
                }
                .disabled(competitive || UpscaleQuality(rawValue: upscale) ?? .off == .off)
            }
        } label: {
            Label("Stream", systemImage: "dial.medium")
                .foregroundStyle(wifi == .weak ? AnyShapeStyle(.orange) : AnyShapeStyle(.primary))
        }
        .help(wifi.title)
        .task {
            while !Task.isCancelled {
                wifi = .now
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    private static func name(_ level: UpscaleQuality) -> String {
        switch level {
        case .off: String(localized: L10n.commonOff)
        case .ultraQuality: String(localized: L10n.appleFluxUltraQuality)
        case .quality: String(localized: L10n.appleFluxQuality)
        case .balanced: String(localized: L10n.appleFluxBalanced)
        case .performance: String(localized: L10n.appleFluxPerformance)
        }
    }
}
// End: StreamQuickMenu

// MARK: - PadStatusBar
// Status bar with controller and time. Links: DropBar.swift, GamepadManager.swift.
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
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(level <= 0.15 && !pad.isCharging ? Color.red : .primary)
                        }
                    }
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
            if let tag { Text(tag).font(.system(size: 10, weight: .bold)) }
        }
    }
}
// End: PadStatusBar

// MARK: - PadQuickSettings
// Quick settings opened by the controller. Links: PadStrengthRow.swift, DefaultsKeys.swift,
// ControllerTester.swift, DualSenseTriggerEffect.swift.
private struct PadQuickSettings: View {
    let pad: GamepadManager.DiscoveredController
    @AppStorage(DefaultsKey.padRumble) private var rumble = SettingDefault.padRumble
    @AppStorage(DefaultsKey.padRumbleStrength) private var rumbleStrength = 1.0
    @AppStorage(DefaultsKey.padTriggerStrength) private var triggerStrength = 1.0
    @StateObject private var tester = ControllerTester()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(pad.name).font(.headline)
            Toggle(L10n.appleFluxRumbleShort, isOn: $rumble).toggleStyle(.switch)
            PadStrengthRow(title: String(localized: L10n.appleFluxRumble), value: $rumbleStrength, range: 0.25...1.5)
                .disabled(!rumble)
            Button(L10n.appleFluxTestRumble, action: testRumble).disabled(!rumble || !pad.hasHaptics)
            if pad.hasAdaptiveTriggers {
                Divider()
                PadStrengthRow(title: String(localized: L10n.appleFluxTrigger), value: $triggerStrength, range: 0...1.5)
                Text(triggerStrength == 0 ? L10n.appleFluxTriggersOff : L10n.appleFluxPullR2)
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
// End: PadQuickSettings

// MARK: - PadLink
// Battery and connection of the pad.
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
// End: PadLink

// MARK: - HostPowerPill
// Wake, sleep and power off buttons of a host. Links: DesignSystem.swift, HostCards.swift.
struct HostPowerPill: View {
    let actions: HostActions

    var body: some View {
        HStack(spacing: 4) {
            if let wake = actions.wake { button(String(localized: L10n.appleFluxWake), "bolt.fill", DS.online, wake) }
            ForEach([("power.sleep", L10n.appleFluxSleep, "powersleep"), ("power.reboot", L10n.appleFluxRestart, "restart"),
                     ("power.shutdown", L10n.appleFluxShutDown, "power")], id: \.0) { id, title, symbol in
                let action = actions.power.first { $0.id == id && $0.available }
                button(String(localized: title), symbol, id == "power.sleep" ? Color(red: 0.55, green: 0.6, blue: 1) : Color(red: 1, green: 0.42, blue: 0.38),
                       action.map { offered in { actions.runPower(offered) } })
            }
        }
        .padding(3)
        .glassBackground(Capsule())
    }

    private func button(_ title: String, _ symbol: String, _ tint: Color, _ run: (() -> Void)?) -> some View {
        Button { run?() } label: {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(run == nil ? Color.white.opacity(0.3) : tint)
                .frame(width: 22, height: 22)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(run == nil)
        .help(title)
        .accessibilityLabel(title)
    }
}
// End: HostPowerPill
#endif
