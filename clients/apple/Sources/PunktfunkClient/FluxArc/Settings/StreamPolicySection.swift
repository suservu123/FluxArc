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
            row("Next session pauses the search for other computers and holds automatic bitrate when the network is unstable. See Detailed stats for network and thermal status.") {
                Toggle("FluxArc Boost", isOn: $boost)
            }.settingBadge("bolt.shield.fill", .purple)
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
