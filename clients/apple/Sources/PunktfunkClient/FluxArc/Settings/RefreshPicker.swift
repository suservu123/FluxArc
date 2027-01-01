#if os(macOS)
import PunktfunkShared
import AppKit
import PunktfunkKit
import SwiftUI

// MARK: - RefreshPicker
// Frame rate choice. Links: SettingsOptions.swift, EffectiveSettings.swift, L10n.swift.
struct RefreshPicker: View {
    let title: String
    @Binding var hz: Int?
    var inherits = false
    @State private var typing = false

    private static let customTag = -1
    private var listed: [Int] { SettingsOptions.refreshRates(including: 0) }
    private var isCustom: Bool { hz.map { typing || !listed.contains($0) } ?? false }
    private var panelMax: Int { NSScreen.main?.maximumFramesPerSecond ?? 60 }

    var body: some View {
        Picker(title, selection: selection) {
            if inherits { Text(L10n.appleFluxInherit).tag(Int?.none) }
            ForEach(listed, id: \.self) { Text(SettingsOptions.refreshLabel($0)).tag(Optional($0)) }
            Text(L10n.playerResolutionCustom).tag(Optional(Self.customTag))
        }
        if isCustom {
            LabeledContent("Custom rate (\(RefreshRate.customFloor)–\(panelMax) Hz)") {
                TextField("Hz", value: typed, format: .number.grouping(.never))
                    .labelsHidden().multilineTextAlignment(.trailing).frame(width: 70)
            }
        }
    }

    private var selection: Binding<Int?> {
        Binding(
            get: { isCustom ? Self.customTag : hz },
            set: { pick in
                typing = pick == Self.customTag
                guard typing else { hz = pick; return }
                if (hz ?? 0) == 0 { hz = panelMax }
            })
    }

    private var typed: Binding<Int> {
        Binding(
            get: { hz ?? panelMax },
            set: { typing = true; hz = RefreshRate.custom($0, panelMax: panelMax) })
    }
}
// End: RefreshPicker
#endif
