#if os(macOS)
import PunktfunkShared
import SwiftUI

// MARK: - PadTestSection
// Section of the test page. Links: ControllerTestView.swift.
struct PadTestSection: View {
    let empty: Bool
    @State private var showsModels = false

    var body: some View {
        if empty {
            Section(String(localized: L10n.appleFluxConnectPadShort)) {
                Label("USB: plug the controller into this Mac.", systemImage: "cable.connector")
                Label(String(localized: L10n.appleFluxBtHint),
                      systemImage: "dot.radiowaves.left.and.right")
                    .fixedSize(horizontal: false, vertical: true)
                Text(String(localized: L10n.appleFluxTestOpens))
                    .settingNote()
                DisclosureGroup(isExpanded: $showsModels) {
                    ControllerTestView(embedded: true)
                } label: {
                    Text(String(localized: L10n.appleFluxLook3d)).foldLabel($showsModels)
                }
            }
        } else {
            Section(String(localized: L10n.appleFluxTest)) { ControllerTestView(embedded: true) }
        }
    }
}
// End: PadTestSection
#endif
