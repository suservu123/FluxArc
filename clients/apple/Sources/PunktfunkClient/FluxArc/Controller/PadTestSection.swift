#if os(macOS)
import SwiftUI

// MARK: - PadTestSection
// Section of the test page. Links: ControllerTestView.swift.
struct PadTestSection: View {
    let empty: Bool
    @State private var showsModels = false

    var body: some View {
        if empty {
            Section("Connect a controller") {
                Label("USB: plug the controller into this Mac.", systemImage: "cable.connector")
                Label("Bluetooth: hold the controller's pairing button until its light flashes, then pick it in System Settings.",
                      systemImage: "dot.radiowaves.left.and.right")
                    .fixedSize(horizontal: false, vertical: true)
                Text("The button, stick, trigger and rumble test opens here by itself once FluxArc sees the controller.")
                    .settingNote()
                DisclosureGroup(isExpanded: $showsModels) {
                    ControllerTestView(embedded: true)
                } label: {
                    Text("Look at the 3D controllers").foldLabel($showsModels)
                }
            }
        } else {
            Section("Test") { ControllerTestView(embedded: true) }
        }
    }
}
// End: PadTestSection
#endif
