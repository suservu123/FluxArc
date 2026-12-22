// Speed check of a host reached over the tailnet, kept per host and shown on its card.
// It reuses the speed test's own probe (a probe-only session), so the number is the streaming
// path's ceiling. A host on the local network is not measured: it needs no tailnet.

import Foundation
import Observation
import PunktfunkKit
import SwiftUI

#if os(macOS)
@MainActor @Observable
final class LinkBench {
    static let shared = LinkBench()
    private var probe: PunktfunkConnection?
    private var generation = 0
    private var handshake: [HostEndpoint: Int] = [:]

    func noteProbe(_ endpoint: HostEndpoint, milliseconds: Int?) {
        if handshake.count > 256 { handshake.removeAll() }
        handshake[endpoint] = milliseconds
    }

    func probeTime(_ host: StoredHost) -> Int? {
        handshake[HostEndpoint(address: host.address, port: host.port)]
    }

    func suspend() {
        generation &+= 1
        if let conn = probe {
            probe = nil
            Task.detached { conn.close() }
        }
    }

    struct Result: Codable, Equatable {
        var ceilingKbps: Int
        var address: String
    }

    private(set) var results: [UUID: Result]
    private(set) var running: Set<UUID> = []
    /// When each host was last tried. A card that comes back after this has aged measures again.
    private var measuredAt: [UUID: Date] = [:]
    private static let freshFor: TimeInterval = 60
    private static let key = "punktfunk.linkBench"

    private init() {
        results = (UserDefaults.standard.data(forKey: Self.key))
            .flatMap { try? JSONDecoder().decode([UUID: Result].self, from: $0) } ?? [:]
    }

    /// The saved result, only while the host is still at the address it was measured at.
    func result(for host: StoredHost) -> Result? {
        // Preview only: PUNKTFUNK_FAKE_BENCH_KBPS shows a sample number on tailnet cards, for
        // looking at the chip without a host. It is not a measurement and is never saved.
        if let fake = ProcessInfo.processInfo.environment["PUNKTFUNK_FAKE_BENCH_KBPS"].flatMap(Int.init),
           HostRoute.of(host.address) == .tailnet {
            return Result(ceilingKbps: fake, address: host.address)
        }
        return results[host.id].flatMap { $0.address == host.address ? $0 : nil }
    }

    /// Measure `host`: a tailnet host that answers, not tried in the last minute, with no session
    /// or other check running. Takes ten to twenty seconds, off the main thread.
    func measure(_ host: StoredHost) {
        guard !SessionModel.anyStreaming, HostRoute.of(host.address) == .tailnet,
              result(for: host) == nil || -(measuredAt[host.id]?.timeIntervalSinceNow ?? -.infinity) > Self.freshFor,
              running.isEmpty, host.pinnedSHA256 != nil else { return }
        measuredAt[host.id] = Date()
        running.insert(host.id)
        let address = host.address, port = host.port, pin = host.pinnedSHA256
        let id = host.id, ticket = generation
        Task.detached(priority: .utility) {
            let identity = (try? ClientIdentityStore.shared.load())?.identity
            let pq = ClientIdentityStore.pqTrust(for: host)
            var kbps: Int?
            if let conn = try? PunktfunkConnection(
                host: address, port: port, width: 1920, height: 1080, refreshHz: 60,
                pinSHA256: pin, identity: identity, pq: pq,
                deliveryFlags: PunktfunkConnection.deliveryProbeOnly)
            {
                let allowed = await MainActor.run {
                    guard !SessionModel.anyStreaming, self.generation == ticket,
                          conn.usesTailnetBridge else { return false }
                    self.probe = conn
                    return true
                }
                if allowed {
                    let learned = conn.pqPin
                    await MainActor.run { HostStore.shared.keepPQPin(id, learned) }
                    kbps = conn.networkCheck().map { Int($0.ceilingKbps) }
                }
                conn.close()
            }
            await MainActor.run { [kbps] in
                self.running.remove(id)
                self.probe = nil
                guard self.generation == ticket else { return }
                guard let kbps, kbps > 0 else { return }
                self.results[id] = Result(ceilingKbps: kbps, address: address)
                if let data = try? JSONEncoder().encode(self.results) {
                    UserDefaults.standard.set(data, forKey: Self.key)
                }
            }
        }
    }
}

/// The route chip on a host card: the Tailscale mark with the measured speed, or a LAN mark.
struct HostRouteChip: View {
    let host: StoredHost
    let isOnline: Bool
    let busy: Bool
    let size: CGFloat
    private var bench = LinkBench.shared

    init(host: StoredHost, isOnline: Bool, busy: Bool, size: CGFloat) {
        self.host = host; self.isOnline = isOnline; self.busy = busy; self.size = size
    }

    var body: some View {
        let route = HostRoute.of(host.address)
        Group {
            switch route {
            case .tailnet:
                let result = bench.result(for: host)
                // Not connected: no speed to speak of, so say 0.
                let path = isOnline ? TailnetModel.shared.path(forAddress: host.address) : .idle
                let suffix = path == .direct ? " · Direct" : path == .relay ? " · Relay" : ""
                chip(
                    symbol: "circle.grid.3x3.fill",
                    tint: !isOnline ? .secondary : (path == .relay ? .orange : DS.accent),
                    text: (!isOnline
                        ? SpeedTestView.mbpsLabel(kbps: 0)
                        : result.map { SpeedTestView.mbpsLabel(kbps: $0.ceilingKbps) }
                            ?? (bench.running.contains(host.id) ? "Measuring…" : "Tailscale")) + suffix
                        + (isOnline && result != nil && bench.running.contains(host.id) ? " ↻" : ""))
            case .lan:
                chip(symbol: "house.fill", tint: .green, text: "LAN")
            case .other:
                EmptyView()
            }
        }
        .task(id: isOnline && !busy) {
            if isOnline, !busy { bench.measure(host) }
        }
        .help(route == .tailnet
            ? "Reached through Tailscale. Direct is a peer-to-peer link; Relay goes through Tailscale's servers and adds delay." : "On your local network, no Tailscale needed")
    }

    private func chip(symbol: String, tint: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: size * 0.85))
            Text(text).font(.system(size: size, weight: .medium)).lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 7).padding(.vertical, 2)
        .background(Capsule().fill(tint.opacity(0.14)))
        .fixedSize()
    }
}
#endif
