#if os(macOS)
import PunktfunkShared
import SwiftUI
import PunktfunkKit

// MARK: - MacStreamTools
// Buttons and shortcuts available during a stream. Links: SessionModel.swift, PunktfunkConnection.swift.
struct MacStreamTools: View {
    @ObservedObject var model: SessionModel
    let connection: PunktfunkConnection
    @State private var expanded = true
    @State private var hover = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        VStack(spacing: 0) {
            if expanded {
                HStack(spacing: 15) {
                    Button { model.cycleStats() } label: {
                        Label(model.statsVerbosity.label, systemImage: "chart.xyaxis.line")
                    }.help(L10n.appleFluxCycleStats)
                    if model.micAvailable {
                        Button { model.toggleMicMute() } label: {
                            Image(systemName: model.micMuted ? "mic.slash.fill" : "mic.fill")
                        }.help(model.micMuted ? L10n.appleFluxUnmute : L10n.appleFluxMute)
                    }
                    if connection.hostSupportsClipboard && connection.canUseClipboard {
                        Button { model.toggleClipboardSync() } label: {
                            Image(systemName: model.clipboardEnabled ? "clipboard.fill" : "clipboard")
                        }.help(model.clipboardEnabled ? L10n.appleFluxStopClipboard : L10n.appleFluxShareClipboard)
                    }
                    Divider().frame(height: 17)
                    Button { model.leave() } label: {
                        Label("Disconnect", systemImage: "stop.circle.fill").foregroundStyle(.red)
                    }
                }
                .buttonStyle(.plain).padding(.horizontal, 18).padding(.vertical, 12)
                .glassBackground(Capsule()).transition(.opacity)
            }
            Color.clear.frame(width: 240, height: 14).contentShape(Rectangle())
        }
        .onHover { hover = $0; if $0 { expanded = true } }
        .task(id: hover) {
            guard !hover else { return }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { expanded = false }
        }
        .animation(reduced ? nil : .easeOut(duration: 0.16), value: expanded)
    }
}
// End: MacStreamTools
#endif
