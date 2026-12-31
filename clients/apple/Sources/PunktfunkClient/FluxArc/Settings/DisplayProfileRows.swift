#if os(macOS)
import AppKit
import PunktfunkKit
import SwiftUI

// MARK: - DisplayProfileRows
// Saved display profiles. Links: MacGameOverrides.swift, RefreshPicker.swift, UpscaleQuality.swift,
// SettingsOptions.swift.
struct DisplayProfileRows: View {
    @State private var open = false
    @State private var screen = NSScreen.current
    @State private var loaded = NSScreen.current?.displayUUID
    @State private var draft = MacGameOverrides.load(display: NSScreen.current?.displayUUID)

    private var sizes: [MacGameOverrides.Resolution] {
        let family = SettingsOptions.family(width: 1920, height: 1080)
        var sizes = SettingsOptions.resolutionModes(family: family).map {
            MacGameOverrides.Resolution(width: $0.w, height: $0.h)
        }
        if let saved = draft.resolution, !sizes.contains(saved) { sizes.append(saved) }
        return sizes
    }


    var body: some View {
        if let screen, screen.displayUUID != nil {
            DisclosureGroup(isExpanded: $open) {
                Text(screen.panelSummary).font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 5)
                Picker("Resolution", selection: $draft.resolution) {
                    Text("Inherit").tag(MacGameOverrides.Resolution?.none)
                    ForEach(sizes, id: \.self) { size in
                        Text(SettingsOptions.modeLabel(
                            size.width == 0 ? .native : .size, w: size.width, h: size.height))
                            .tag(Optional(size))
                    }
                }
                .padRow()
                RefreshPicker(title: "Refresh rate", hz: $draft.refreshHz, inherits: true).padRow()
                Picker("Upscaling (MetalFX)", selection: $draft.upscale) {
                    Text("Inherit").tag(String?.none)
                    ForEach(UpscaleQuality.allCases, id: \.rawValue) {
                        Text($0.label).tag(Optional($0.rawValue))
                    }
                }
                .padRow()
                Picker("HDR", selection: $draft.hdrEnabled) {
                    Text("Inherit").tag(Bool?.none)
                    Text("On").tag(Optional(true))
                    Text("Off").tag(Optional(false))
                }
                .padRow()
                Text("Applies to the next stream that opens on this screen. A preset or a game's own settings win.")
                    .font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 5)
                Button("Reset to Default") { draft = MacGameOverrides() }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .disabled(draft == MacGameOverrides())
            } label: {
                Text("This display: \(screen.localizedName)")
                    .foldLabel($open)
            }
            .onChange(of: draft) { _, new in if let loaded { new.save(display: loaded) } }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeScreenNotification)) { _ in follow() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in follow() }
        }
    }

    private func follow() {
        screen = NSScreen.current
        guard screen?.displayUUID != loaded else { return }
        loaded = screen?.displayUUID
        draft = .load(display: loaded)
    }
}
// End: DisplayProfileRows
#endif
