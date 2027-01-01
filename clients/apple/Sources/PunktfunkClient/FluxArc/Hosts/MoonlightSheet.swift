#if os(macOS)
import PunktfunkShared
import PunktfunkKit
import SwiftUI

// MARK: - MoonlightHosts
// Saved Moonlight hosts.
enum MoonlightHosts {
    static let key = "fluxarc.moonlight.hosts"
    static func list(_ saved: String) -> [String] { saved.split(separator: "\n").map(String.init) }
    static func add(_ address: String) {
        let hosts = list(UserDefaults.standard.string(forKey: key) ?? "")
        guard !hosts.contains(address) else { return }
        UserDefaults.standard.set((hosts + [address]).joined(separator: "\n"), forKey: key)
    }
}
// End: MoonlightHosts

// MARK: - MoonlightCard
// Card of one Moonlight host. Links: DesignSystem.swift.
struct MoonlightCard: View {
    let address: String
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                Image(systemName: "moon.stars.fill").font(.system(size: 20)).foregroundStyle(DS.accent)
                    .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: address).font(.geist(15, .semibold, relativeTo: .body)).lineLimit(1)
                    Text(verbatim: "Moonlight").font(.geist(12, relativeTo: .caption)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(14)
            .glassBackground(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padStop(radius: 18, id: "moonlight|" + address)
    }
}
// End: MoonlightCard

// MARK: - MoonlightSheet
// Pairing and game list of a Moonlight host. Links: MoonlightHost.swift.
struct MoonlightSheet: View {
    let host: String
    let onStream: (MoonlightHost, MoonlightApp) -> Void

    @Environment(\.dismiss) private var dismiss
    @AppStorage(MoonlightHosts.key) private var saved = ""
    @State private var selected: String?
    @State private var apps: [MoonlightApp] = []
    @State private var paired = false
    @State private var pin: String?
    @State private var busy = false
    @State private var ending: MoonlightApp?
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: host).font(.title2.bold())
            if let selected {
                if let pin {
                    Text(verbatim: String(localized: L10n.appleFluxPinHint))
                    Text(verbatim: pin).font(.system(size: 34, weight: .bold, design: .monospaced))
                } else if !paired {
                    Button { pair(selected) } label: { Text(verbatim: "Pair with \(selected)") }
                        .disabled(busy)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(apps) { app in
                                Button {
                                    dismiss()
                                    onStream(MoonlightHost(address: selected), app)
                                } label: {
                                    Label { Text(verbatim: app.name) } icon: { Image(systemName: "play.fill") }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }
                    }
                    .frame(maxHeight: 220)
                    .disabled(busy)
                    Text(verbatim: String(localized: L10n.appleFluxMoonlightSdr))
                        .font(.geist(11.5, relativeTo: .footnote)).foregroundStyle(.secondary)
                    HStack {
                        Button { endRunning(selected) } label: { Text(verbatim: String(localized: L10n.appleFluxEndRunning)) }
                        Button(role: .destructive) { forget(selected) } label: { Text(verbatim: String(localized: L10n.appleFluxForgetHost)) }
                    }
                    .disabled(busy)
                }
            }
            if busy, pin == nil { ProgressView().controlSize(.small) }
            if let problem { Text(verbatim: problem).foregroundStyle(.red).textSelection(.enabled) }
            HStack {
                Spacer()
                Button { dismiss() } label: { Text(verbatim: String(localized: L10n.commonClose)) }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(width: 440)
        .dsSecondaryButton()
        .dsSheetGlass()
        .onAppear { open(host) }
        .confirmationDialog(
            Text(verbatim: "End \(ending?.name ?? "") on \(host)?"),
            isPresented: Binding(get: { ending != nil }, set: { if !$0 { ending = nil } }), presenting: ending
        ) { app in
            Button(role: .destructive) { end(app) } label: { Text(verbatim: "End \(app.name)") }
            Button(role: .cancel) {} label: { Text(verbatim: String(localized: L10n.commonCancel)) }
        } message: { _ in
            Text(verbatim: String(localized: L10n.appleFluxEndAppNote))
        }
    }

    private func forget(_ host: String) {
        MoonlightHost(address: host).unpair()
        saved = MoonlightHosts.list(saved).filter { $0 != host }.joined(separator: "\n")
        dismiss()
    }

    private func open(_ host: String) {
        selected = host
        apps = []
        pin = nil
        problem = nil
        paired = MoonlightHost(address: host).isPaired
        if paired { load(host) }
    }

    private func load(_ host: String) {
        run(host) { try MoonlightHost(address: host).apps() } then: { apps = $0 }
    }

    private func pair(_ host: String) {
        run(host) {
            try MoonlightHost(address: host).pair { code in
                Task { @MainActor in pin = code }
            }
        } then: { _ in
            paired = true
            load(host)
        }
    }

    private func endRunning(_ host: String) {
        run(host) { try MoonlightHost(address: host).runningAppID() } then: { id in
            guard let id else {
                problem = "No app is running on \(host)."
                return
            }
            ending = apps.first { $0.id == id } ?? MoonlightApp(id: id, name: String(localized: L10n.appleFluxRunningApp))
        }
    }

    private func end(_ app: MoonlightApp) {
        run(host) { try MoonlightHost(address: host).quitApp(id: app.id) } then: { _ in }
    }

    private func run<T: Sendable>(
        _ host: String, _ work: @escaping @Sendable () throws -> T, then: @escaping @MainActor (T) -> Void
    ) {
        guard !busy else { return }
        busy = true
        problem = nil
        Task { @MainActor in
            let result = await Task.detached(priority: .userInitiated) { Result { try work() } }.value
            busy = false
            pin = nil
            guard selected == host else { return }
            switch result {
            case let .success(value): then(value)
            case let .failure(error): problem = error.localizedDescription
            }
        }
    }
}
// End: MoonlightSheet
#endif
