#if os(macOS)
import PunktfunkShared
import Observation
import PunktfunkKit
import SwiftUI

// MARK: - TailnetModel
// State of the Tailscale sign-in and peer list. Links: TailnetNode.swift, FluxBoost.swift,
// SessionModel.swift.
@MainActor @Observable
final class TailnetModel {
    static let shared = TailnetModel()

    enum Badge { case signedOut, working, signedIn }

    private static let enabledKey = "punktfunk.tailnet.enabled"

    private(set) var status: TailnetNode.Status?
    private(set) var failure: String?
    private(set) var enabled = UserDefaults.standard.bool(forKey: TailnetModel.enabledKey)
    @ObservationIgnored private var poller: Task<Void, Never>?

    var badge: Badge {
        guard enabled else { return .signedOut }
        guard let status else { return .working }
        if status.isRunning { return .signedIn }
        return status.authURL != nil ? .signedOut : .working
    }

    var consoleStatus: String {
        guard enabled else { return "" }
        switch badge {
        case .signedIn:
            let who = [status?.selfName, status?.selfIPs.first].compactMap { $0 }.joined(separator: " · ")
            return String(localized: L10n.appleFluxSignedIn) + (who.isEmpty ? "" : " as \(who)")
        case .working: return String(localized: L10n.appleFluxConnecting)
        case .signedOut: return String(localized: L10n.appleFluxFinishSignin)
        }
    }

    private static var stateDir: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Tailnet", isDirectory: true)
    }

    #if DEBUG
    func showDemo() {
        poller?.cancel()
        (enabled, status) = (true, .demo)
    }
    #endif

    func launch() { if enabled { connect() } }

    func connect() {
        failure = nil
        setEnabled(true)
        do { try TailnetNode.shared.start(stateDir: Self.stateDir) } catch { failure = error.localizedDescription }
        poll()
    }

    func path(forAddress address: String) -> TailnetNode.Peer.Path {
        let a = address.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        guard let peer = status?.peers.first(where: { p in
            p.ips.contains(a) || p.address.lowercased() == a
                || p.dnsName.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")) == a
        }) else { return .idle }
        return peer.path
    }

    func disconnect() {
        poller?.cancel()
        poller = nil
        TailnetNode.shared.stop()
        status = nil
        setEnabled(false)
    }

    private func setEnabled(_ on: Bool) {
        enabled = on
        UserDefaults.standard.set(on, forKey: Self.enabledKey)
    }

    private func poll() {
        guard poller == nil else { return }
        poller = Task { [weak self] in
            while !Task.isCancelled {
                if SessionModel.anyStreaming && !FluxBoost.watchingRoute {
                    try? await Task.sleep(for: .seconds(5))
                    continue
                }
                let s = await Task.detached(priority: .utility) { TailnetNode.shared.status() }.value
                guard let self, !Task.isCancelled else { return }
                self.status = s
                try? await Task.sleep(for: .seconds(s?.isRunning == true ? 5 : 2))
            }
        }
    }
}
// End: TailnetModel
#endif
