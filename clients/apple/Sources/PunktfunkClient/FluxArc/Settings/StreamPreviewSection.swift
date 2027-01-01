#if os(macOS)
import AppKit
import PunktfunkKit
import PunktfunkShared
import SwiftUI

// MARK: - StreamPreview
// Preview of what the chosen settings will look like. Links: StreamPreview.swift, NeuralSettings.swift,
// NeuralStage.swift, StreamPreset.swift.
@MainActor
extension StreamPreview {
    static func here(_ preset: StreamPreset?) -> StreamPreview {
        let screen = NSScreen.current
        var settings = EffectiveSettings.resolve(host: nil, display: screen?.displayUUID)
        if let preset { settings = settings.applying(preset.overrides) }
        // Link: "clone.competitive" is also used in DisplaySleepGuard.swift, HostQuick.swift, SessionPolicy.swift.
        if UserDefaults.standard.bool(forKey: "clone.competitive") { settings.prioritizeInput() }
        return StreamPreview(
            settings, native: screen.map(NativeDisplay.mode(on:)) ?? (width: 1920, height: 1080, hz: 60),
            hdrScreen: screenHasHDR)
    }

    static var screenHasHDR: Bool {
        (NSScreen.current?.maximumPotentialExtendedDynamicRangeColorComponentValue ?? 1) > 1
    }
}

struct SavedNote: View {
    let text: String
    var open: (() -> Void)?

    static let competitive = String(localized: L10n.appleFluxPreviewPaused)

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(text, systemImage: "pause.circle").settingNote()
            if let open { Button(L10n.appleFluxShowCompetitive, action: open).padStop(radius: 8) }
        }
    }
}

struct StreamPreviewSection: View {
    let preset: StreamPreset?
    @AppStorage(NeuralSettings.modeKey) private var filter = NeuralMode.off
    @State private var changes = 0

    var body: some View {
        let p = (changes, StreamPreview.here(preset)).1
        Section {
            VStack(alignment: .leading, spacing: 10) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { steps(p, arrow: "arrow.right") }
                    VStack(spacing: 8) { steps(p, arrow: "arrow.down") }
                }
                HStack(spacing: 8) {
                    fact(String(localized: L10n.appleFluxTarget), "\(p.hz) Hz")
                    fact("HDR", p.hdr ? String(localized: L10n.commonOn) : String(localized: L10n.commonOff))
                    fact(String(localized: L10n.appleFluxPreviewFilter), filterText)
                }
                if let note = p.note {
                    Label(note, systemImage: "info.circle").settingNote()
                }
                Text("Expected for the next stream on this screen\(preset.map { " with \($0.name)" } ?? ""). \(preset == nil ? "A preset or a game" : "A game")'s own settings can change it. The stream overlay shows the real frame rate.")
                    .settingNote()
            }
            .padding(.vertical, 6)
        } header: {
            Text(L10n.appleFluxPreviewTitle)
        }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification).receive(on: RunLoop.main)) { _ in changes += 1 }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in changes += 1 }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeScreenNotification)) { _ in changes += 1 }
    }

    private var filterText: String {
        guard filter != .off else { return String(localized: L10n.commonOff) }
        return NeuralStage.isInstalled ? filter.label : String(localized: L10n.appleFluxNoModel)
    }

    @ViewBuilder private func steps(_ p: StreamPreview, arrow: String) -> some View {
        step(String(localized: L10n.appleFluxPcStream), p.stream?.text ?? String(localized: L10n.appleFluxFollowsWindow))
        Image(systemName: arrow).foregroundStyle(.tint).accessibilityHidden(true)
        step(String(localized: L10n.appleFluxUpscaler), p.upscaling)
        Image(systemName: arrow).foregroundStyle(.tint).accessibilityHidden(true)
        step(String(localized: L10n.appleFluxShownMac), p.picture?.text ?? String(localized: L10n.appleFluxWindowSize))
    }

    private func step(_ title: String, _ value: String) -> some View {
        VStack(spacing: 3) {
            Text(title).font(.geist(12, relativeTo: .caption)).foregroundStyle(.secondary)
            Text(value).font(.geist(13.5, .semibold, relativeTo: .body)).monospacedDigit()
                .multilineTextAlignment(.center)
        }
        .fixedSize(horizontal: true, vertical: false)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func fact(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.geist(12, relativeTo: .caption)).foregroundStyle(.secondary)
            Text(value).font(.geist(13, .medium, relativeTo: .body)).monospacedDigit().lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }
}
// End: StreamPreview
#endif
