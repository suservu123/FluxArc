#if os(macOS)
import PunktfunkKit
import SwiftUI

// MARK: - HostPanel
// Drop panel with information about one PC. Links: DropPanel.swift, MacAppearance.swift, HostStore.swift,
// StoredHost.swift.
@MainActor
final class HostPanel {
    static let shared = HostPanel()
    private let drop = DropPanel(width: 580, side: .left)

    func toggle(_ host: StoredHost, store: HostStore) {
        drop.toggle(HostDrop(panel: drop, name: host.displayName, hostID: host.id, store: store))
    }
}

private struct HostDrop: View {
    let panel: DropPanel
    let name: String
    let hostID: StoredHost.ID
    let store: HostStore

    var body: some View {
        DropSheet(panel: panel, title: name, symbol: "desktopcomputer") {
            MacHostPage(hostID: hostID, store: store) { panel.close() }
                .modifier(MacTint())
                .clipShape(RoundedRectangle(cornerRadius: 20))
        }
        .preferredColorScheme(.dark)
    }
}

struct MacHostPage: View {
    let hostID: StoredHost.ID
    let store: HostStore
    var section: HostSection = .overview
    var close: () -> Void = {}

    var body: some View {
        HostSectionsView(hostID: hostID, store: store, section: section) { request in
            MacHostRouter.shared.send(request)
            close()
        }
        .font(.geist(13, relativeTo: .body))
    }
}
// End: HostPanel
#endif
