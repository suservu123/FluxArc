#if os(macOS)
import AppKit
import PunktfunkKit
import SwiftUI
import PunktfunkShared

struct StreamPolicySection: View {
    @AppStorage("fluxarc.boost") private var boost = true
    @AppStorage("clone.competitive") private var competitive = false
    @AppStorage("clone.networkPolicy") private var network = NetworkPolicy.inherited
    @AppStorage("clone.instantResume") private var resume = true
    @AppStorage(AirRadio.settingKey) private var pauseAirDrop = false
    @State private var permission = AirRadio.permission
    @State private var explaining = false
    @State private var radio = AirRadioChannel.live.state
    var body: some View {
        Section("Session defaults") {
            row("Next session pauses the search for other computers and holds automatic bitrate when the network is unstable. See Detailed stats for network and thermal status.") {
                Toggle("FluxArc Boost", isOn: $boost)
            }.settingBadge("bolt.shield.fill", .purple)
            row(airDropCaption) {
                Toggle("Pause AirDrop While Streaming", isOn: pauseChoice)
                if pauseAirDrop && permission == .needsApproval {
                    Button("Open System Settings") { permission = AirRadio.allow() }
                }
            }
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
            .task(id: pauseAirDrop) {
                while pauseAirDrop, !Task.isCancelled {
                    radio = AirRadioChannel.live.state
                    try? await Task.sleep(for: .seconds(1))
                }
            }
            row(competitive
                ? "Next session uses automatic bitrate, low latency, newest-frame pacing, VRR, no V-Sync, 8-bit SDR and no upscaling. Your saved settings stay unchanged."
                : "") {
                Toggle("Competitive Mode", isOn: $competitive)
            }.settingBadge("scope", .orange)
            row("Smart Network uses automatic bitrate on selected connections.") {
                Picker("Smart Network", selection: $network) {
                    ForEach(NetworkPolicy.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .disabled(competitive)
            }.settingBadge("network", .blue)
            row("Instant Resume retries after a temporary disconnect.") {
                Toggle("Instant Resume", isOn: $resume)
            }.settingBadge("arrow.triangle.2.circlepath", .mint)
        }
    }

    private var pauseChoice: Binding<Bool> {
        Binding(get: { pauseAirDrop }, set: { on in
            if !on {
                pauseAirDrop = false
                Task { permission = await AirRadio.remove() }
            } else if permission == .allowed {
                pauseAirDrop = true
            } else {
                explaining = true
            }
        })
    }

    private var airDropCaption: String {
        guard pauseAirDrop else {
            return "Nearby Apple devices can interrupt your Wi-Fi. This pauses AirDrop, Handoff and iPhone syncing during a stream. Turning it on applies from the next stream."
        }
        switch permission {
        case .allowed:
            return radioCaption
        case .needsApproval:
            return "Turn on FluxArc under Allow in the Background to finish. macOS asks for this once."
        case .off, .failed:
            return "FluxArc couldn't ask macOS for permission. Turn this off and on again."
        }
    }

    private var radioCaption: String {
        switch radio {
        case .idle: "Ready. AirDrop, Handoff and iPhone syncing pause during a stream over Wi-Fi, then come back."
        case .noHelper: "macOS allowed this, but the FluxArc helper isn't answering. AirDrop stays on. Turn this off and on again."
        case .waiting: "Asking macOS to pause AirDrop. It may still be on."
        case .notNeeded: "This stream doesn't use Wi-Fi, so AirDrop stays on."
        case .paused: "Paused now. AirDrop, Handoff and iPhone syncing come back when the stream ends."
        case .alreadyOff: "AirDrop's radio was already off. FluxArc leaves it off after the stream."
        case .noRadio: "This Mac has no AirDrop radio to pause."
        case .restoring: "Turning AirDrop back on."
        case .pauseFailed: "Couldn't pause AirDrop. Your stream continues with it on."
        case .restoreFailed: "Couldn't turn AirDrop back on. Restart your Mac to bring it back."
        }
    }

    private func row(_ caption: String, @ViewBuilder control: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            control().frame(minHeight: 22)
            if !caption.isEmpty {
                Text(caption).font(.geist(11.5, relativeTo: .footnote)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 5)
    }
}
#endif
