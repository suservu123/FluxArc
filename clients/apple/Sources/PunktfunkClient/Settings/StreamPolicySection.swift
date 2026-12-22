#if os(macOS)
import SwiftUI
import PunktfunkShared

struct StreamPolicySection: View {
    @AppStorage("fluxarc.boost") private var boost = true
    @AppStorage("clone.competitive") private var competitive = false
    @AppStorage("clone.networkPolicy") private var network = NetworkPolicy.inherited
    @AppStorage("clone.instantResume") private var resume = true
    var body: some View {
        Section("Session defaults") {
            Toggle("FluxArc Boost", isOn: $boost)
                .settingBadge("bolt.shield.fill", .purple)
            Text("Next session pauses background browsing, guards automatic bitrate and reduces Smart upscaling under heat. See Detailed stats for network and thermal status.")
                .font(.caption).foregroundStyle(.secondary)
            Toggle("Competitive Mode", isOn: $competitive)
                .settingBadge("scope", .orange)
            Picker("Smart Network", selection: $network) {
                ForEach(NetworkPolicy.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .disabled(competitive)
            .settingBadge("network", .blue)
            Toggle("Instant Resume", isOn: $resume)
                .settingBadge("arrow.triangle.2.circlepath", .mint)
            Text(competitive
                ? "Next session uses automatic bitrate, low latency, newest-frame pacing, VRR, no V-Sync, 8-bit SDR and no upscaling. Your saved settings stay unchanged."
                : "Smart Network uses automatic bitrate on selected connections. Instant Resume retries after a temporary disconnect.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}
#endif
