// TailnetModel.swift — the app's single view of its in-process Tailscale node (macOS).
// The toolbar button and the Add host section both read this, so they never disagree. The node
// lives and dies inside this app: it is not a system VPN and changes nothing outside it.
#if os(macOS)
import Observation
import PunktfunkKit
import SwiftUI

@MainActor @Observable
final class TailnetModel {
    static let shared = TailnetModel()

    enum Badge { case signedOut, working, signedIn }

    private static let enabledKey = "punktfunk.tailnet.enabled"

    private(set) var status: TailnetNode.Status?
    private(set) var failure: String?
    /// Whether the user turned the node on: it then starts by itself at the next launch.
    private(set) var enabled = UserDefaults.standard.bool(forKey: TailnetModel.enabledKey)
    @ObservationIgnored private var poller: Task<Void, Never>?

    var badge: Badge {
        guard enabled else { return .signedOut }
        guard let status else { return .working }
        if status.isRunning { return .signedIn }
        return status.authURL != nil ? .signedOut : .working
    }

    /// One line for the console's Settings row: where the node stands, empty while it is off.
    var consoleStatus: String {
        guard enabled else { return "" }
        switch badge {
        case .signedIn:
            let who = [status?.selfName, status?.selfIPs.first].compactMap { $0 }.joined(separator: " · ")
            return "Signed in" + (who.isEmpty ? "" : " as \(who)")
        case .working: return "Connecting…"
        case .signedOut: return "Finish signing in on the page that opened in your browser"
        }
    }

    private static var stateDir: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Tailnet", isDirectory: true)
    }

    /// At app start: bring the node back if it was on.
    func launch() { if enabled { connect() } }

    func connect() {
        failure = nil
        setEnabled(true)
        do { try TailnetNode.shared.start(stateDir: Self.stateDir) } catch { failure = error.localizedDescription }
        poll()
    }

    /// Stops the node. The key stays on disk, so connecting again needs no new sign-in.
    /// How packets reach the tailnet device a saved host's address names, if the node knows it.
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
                // Boost reads local path state only for a session using the in-app bridge.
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
#endif
