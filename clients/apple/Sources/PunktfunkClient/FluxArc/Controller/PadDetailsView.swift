#if os(macOS)
import GameController
import PunktfunkKit
import PunktfunkShared
import SwiftUI

// MARK: - PadDetailsView
// Details of the connected controller. Links: PadRawReader.swift.
struct PadDetailsView: View {
    @ObservedObject var reader: PadRawReader

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let firmware = reader.firmware {
                Text("Firmware \(firmware)").foregroundStyle(.secondary).textSelection(.enabled)
            }
            if reader.isEdge {
                card("DualSense Edge") {
                    stop(String(localized: L10n.appleFluxL2Stop), reader.state.leftStop)
                    stop(String(localized: L10n.appleFluxR2Stop), reader.state.rightStop)
                }
            }
        }
        .font(.geist(12, relativeTo: .caption))
    }

    private func card<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.geist(15, .semibold, relativeTo: .subheadline))
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.08)))
    }

    private func lamp(_ name: String, _ on: Bool) -> some View {
        Text(name)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(Capsule().fill(on ? Color.accentColor : Color.secondary.opacity(0.18)))
    }

    private func stop(_ name: String, _ position: Int) -> some View {
        HStack(spacing: 4) {
            Text(name).foregroundStyle(.secondary)
            Spacer()
            ForEach(Array([L10n.appleFluxFull, L10n.appleFluxMedium, L10n.appleFluxShort].map { String(localized: $0) }.enumerated()), id: \.offset) { i, label in
                lamp(label, i == position)
            }
        }
    }
}
// End: PadDetailsView
#endif
