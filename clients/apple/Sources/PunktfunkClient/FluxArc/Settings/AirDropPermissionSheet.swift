#if os(macOS)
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
                Text("Allow FluxArc to pause AirDrop?").font(.geist(20, .semibold, relativeTo: .title2))
            }
            point("wifi", "Why", "A nearby iPhone or iPad can take over your Mac's Wi-Fi for a moment. Your stream then freezes and loses quality.")
            point("pause.circle", "What it does", "During a stream over Wi-Fi, AirDrop, Handoff and iPhone syncing stop working. They come back when the stream ends or FluxArc quits.")
            point("key", "Why a password", "macOS lets only an administrator change this. System Settings opens at Login Items & Extensions: scroll to the list of background apps, turn on FluxArc, then enter your Mac password or use Touch ID if macOS asks.")
            point("hand.raised", "Your privacy", "Only macOS sees your password. FluxArc never sees, stores or sends it, and doesn't collect information about you.")
            Text("You can choose Not Now and turn this on later in Settings. Turning it off there also removes the permission.")
                .font(.geist(12, relativeTo: .footnote)).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Not Now") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .buttonStyle(.bordered)
                Button("Open System Settings") {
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

    private func point(_ symbol: String, _ title: LocalizedStringKey, _ text: LocalizedStringKey) -> some View {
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
            .alert("macOS didn't register the helper", isPresented: $refused) {
                Button("OK") {}
            } message: {
                Text("AirDrop stays on. You can try again in Settings → General.")
            }
    }
}
// End: AirDropPermissionAsk
#endif
