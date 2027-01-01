#if os(macOS)
import AppKit
import PunktfunkKit
import SwiftUI
import PunktfunkShared

// MARK: - StreamPolicySection
// Stream policy and AirDrop pause settings. Links: AirRadio.swift, AirRadioChannel.swift,
// StreamPolicy.swift, AirDropPermissionSheet.swift.
struct StreamPolicySection: View {
    // Link: "fluxarc.boost" is also used in SessionModel.swift.
    @AppStorage("fluxarc.boost") private var boost = true
    // Link: "clone.competitive" is also used in DisplaySleepGuard.swift, HostQuick.swift, SessionPolicy.swift.
    @AppStorage("clone.competitive") private var competitive = false
    // Link: "clone.networkPolicy" is also used in SessionPolicy.swift.
    @AppStorage("clone.networkPolicy") private var network = NetworkPolicy.inherited
    // Link: "clone.instantResume" is also used in SessionModel.swift.
    @AppStorage("clone.instantResume") private var resume = true
    @AppStorage(AirRadio.settingKey) private var pauseAirDrop = false
    @State private var permission = AirRadio.permission
    @State private var explaining = false
    @State private var removing = false
    @State private var radio = AirRadioChannel.live.state
    var body: some View {
        Section {
            row(String(localized: L10n.appleFluxBoostNote)) {
                Toggle("FluxArc Boost", isOn: $boost)
            }.settingBadge("bolt.shield.fill", .purple)
            VStack(alignment: .leading, spacing: 6) {
                Toggle(L10n.appleFluxAirdropPause, isOn: pauseChoice).frame(minHeight: 22).disabled(removing)
                if let status = AirDropStatus(wanted: pauseAirDrop, permission: removing ? .off : permission, radio: radio) {
                    AirDropStatusLine(status: status) {
                        if !pauseAirDrop { remove() }
                        else if status.action == .openSettings { permission = AirRadio.allow() }
                        else { explaining = true }
                    }
                } else {
                    Text(L10n.appleFluxAirdropNote)
                        .settingNote()
                }
            }
            .padding(.vertical, 5)
            .settingBadge("airplane", .teal)
            .sheet(isPresented: $explaining) {
                AirDropPermissionSheet {
                    pauseAirDrop = true
                    permission = AirRadio.allow()
                }
                .dsSheetGlass()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                permission = AirRadio.permission
            }
            .task {
                while !Task.isCancelled {
                    radio = AirRadioChannel.live.state
                    try? await Task.sleep(for: .seconds(1))
                }
            }
            row(competitive
                ? String(localized: L10n.appleFluxCompetitiveNote)
                : "") {
                Toggle(L10n.appleFluxCompetitiveMode, isOn: $competitive)
            }.settingBadge("scope", .orange)
            row(String(localized: L10n.appleFluxSmartNote)) {
                Picker(L10n.appleFluxSmartNetwork, selection: $network) {
                    ForEach(NetworkPolicy.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .disabled(competitive)
            }.settingBadge("network", .blue)
            row(String(localized: L10n.appleFluxResumeNote)) {
                Toggle(L10n.appleFluxInstantResume, isOn: $resume)
            }.settingBadge("arrow.triangle.2.circlepath", .mint)
        } header: {
            Text(L10n.appleFluxSessionDefaults)
        } footer: {
            Text(L10n.appleFluxAirdropNow)
                .settingNote()
        }
    }

    private var pauseChoice: Binding<Bool> {
        Binding(get: { pauseAirDrop }, set: { on in
            if !on {
                pauseAirDrop = false
                remove()
            } else if permission == .allowed {
                pauseAirDrop = true
                AirRadioChannel.live.refresh()
            } else {
                explaining = true
            }
        })
    }

    private func remove() {
        removing = true
        Task {
            permission = await AirRadio.remove()
            removing = false
        }
    }

    private func row(_ caption: String, @ViewBuilder control: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            control().frame(minHeight: 22)
            if !caption.isEmpty {
                Text(caption).settingNote()
            }
        }
        .padding(.vertical, 5)
    }
}
// End: StreamPolicySection

// MARK: - AirDropStatusLine
// Coloured status line with its button. Links: AirDropStatus.swift.
struct AirDropStatusLine: View {
    let status: AirDropStatus
    let act: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { title.fixedSize(); Spacer(minLength: 0); button }
                VStack(alignment: .leading, spacing: 6) { title; button }
            }
            Text(status.detail).settingNote()
        }
    }

    private var title: some View {
        Label(status.title, systemImage: symbol)
            .font(.geist(13, .semibold, relativeTo: .body))
            .foregroundStyle(tint)
    }

    @ViewBuilder private var button: some View {
        switch status.action {
        case .allow: Button(L10n.appleFluxAllow, action: act).padStop(radius: 8)
        case .retry: Button(L10n.appleFluxTryAgain, action: act).padStop(radius: 8)
        case .openSettings: Button(L10n.appleFluxOpenSettings, action: act).padStop(radius: 8)
        case nil: EmptyView()
        }
    }

    private var symbol: String {
        switch status.tone {
        case .blocked: "exclamationmark.triangle.fill"
        case .quiet: "minus.circle"
        case .ready: "checkmark.circle"
        case .active: "pause.circle.fill"
        }
    }

    private var tint: Color {
        switch status.tone {
        case .blocked: .orange
        case .quiet: .white.opacity(0.75)
        case .ready, .active: .green
        }
    }
}
// End: AirDropStatusLine
#endif
