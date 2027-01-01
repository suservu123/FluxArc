#if os(macOS)
import PunktfunkShared
import PunktfunkKit
import SwiftUI

// MARK: - AirDropPermissionSheet
// Explains the AirDrop permission before opening System Settings. Links: DesignSystem.swift.
struct AirDropPermissionSheet: View {
    let allow: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                Image(systemName: "airplane")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(DS.accentGradient, in: RoundedRectangle(cornerRadius: DS.radiusControl))
                    .accessibilityHidden(true)
                Text(L10n.appleFluxAirdropAllowTitle).font(.geist(20, .semibold, relativeTo: .title2))
            }
            point("wifi", String(localized: L10n.appleFluxWhy), String(localized: L10n.appleFluxWhyBody))
            point("pause.circle", String(localized: L10n.appleFluxWhat), String(localized: L10n.appleFluxWhatBody))
            point("key", String(localized: L10n.appleFluxWhyPassword), String(localized: L10n.appleFluxWhyPasswordBody))
            point("hand.raised", String(localized: L10n.appleFluxPrivacy), String(localized: L10n.appleFluxPrivacyBody))
            Text(String(localized: L10n.appleFluxNotNowNote))
                .font(.geist(12, relativeTo: .footnote)).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button(L10n.appleFluxNotNow) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .buttonStyle(.bordered)
                Button(L10n.appleFluxOpenSettings) {
                    dismiss()
                    allow()
                }
                .keyboardShortcut(.defaultAction)
                .glassProminentButtonStyle()
            }
        }
        .padding(26)
        .frame(width: 500)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func point(_ symbol: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(DS.accent)
                .frame(width: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.geist(14, .semibold, relativeTo: .headline))
                Text(text).font(.geist(13, relativeTo: .body)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
// End: AirDropPermissionSheet

// MARK: - AirDropPermissionAsk
// Asks once at launch and renews the helper after an update. Links: AirRadio.swift.
struct AirDropPermissionAsk: ViewModifier {
    let idle: Bool
    @AppStorage(AirRadio.askedKey) private var asked = false
    @AppStorage(AirRadio.settingKey) private var pauseAirDrop = false
    @AppStorage("fluxarc.airDropAskOwed") private var owed = false
    @State private var asking = false
    @State private var answer: AirRadio.Permission?
    @State private var refused = false

    private var due: Bool {
        AirRadio.shouldAsk(pause: pauseAirDrop, asked: asked, owed: owed, permission: AirRadio.permission)
    }

    func body(content: Content) -> some View {
        content
            .task(id: idle) {
                guard idle, Bundle.main.bundleIdentifier == "io.unom.punktfunk.clone" else { return }
                if pauseAirDrop, let renewed = await AirRadio.renewAfterUpdate(), renewed != .allowed { owed = true }
                guard due else { return }
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, due else { return }
                answer = nil
                asking = true
            }
            .sheet(isPresented: $asking, onDismiss: {
                asked = true
                if answer == nil { pauseAirDrop = false }
                refused = answer == .failed
            }) {
                AirDropPermissionSheet {
                    pauseAirDrop = true
                    answer = AirRadio.allow()
                }
                .onAppear { owed = false }
                .dsSheetGlass()
            }
            .alert(L10n.appleFluxHelperUnregistered, isPresented: $refused) {
                Button("OK") {}
            } message: {
                Text(L10n.appleFluxAirdropStaysRetry)
            }
    }
}
// End: AirDropPermissionAsk
#endif
