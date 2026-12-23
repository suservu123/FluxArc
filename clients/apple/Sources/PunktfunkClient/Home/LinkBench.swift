// How a host is reached: the route chip on its card, and the last handshake time.

import Foundation
import Observation
import PunktfunkKit
import SwiftUI

#if os(macOS)
@MainActor @Observable
final class LinkBench {
    static let shared = LinkBench()

    /// The last link speed a stream to each host measured. Nothing measures outside a stream.
    private(set) var measured: [UUID: Int] =
        (UserDefaults.standard.data(forKey: "fluxarc.linkKbps"))
            .flatMap { try? JSONDecoder().decode([UUID: Int].self, from: $0) } ?? [:]

    func note(_ host: UUID, kbps: Int) {
        guard kbps > 0, measured[host] != kbps else { return }
        measured[host] = kbps
        UserDefaults.standard.set(try? JSONEncoder().encode(measured), forKey: "fluxarc.linkKbps")
    }
    private var handshake: [HostEndpoint: Int] = [:]

    func noteProbe(_ endpoint: HostEndpoint, milliseconds: Int?) {
        if handshake.count > 256 { handshake.removeAll() }
        handshake[endpoint] = milliseconds
    }

    func probeTime(_ host: StoredHost) -> Int? {
        handshake[HostEndpoint(address: host.address, port: host.port)]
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
                // Speed is measured by the stream itself, never from here.
                let path = isOnline ? TailnetModel.shared.path(forAddress: host.address) : .idle
                let suffix = path == .direct ? " · Direct" : path == .relay ? " · Relay" : ""
                chip(
                    symbol: "circle.grid.3x3.fill",
                    tint: !isOnline ? .secondary : (path == .relay ? .orange : DS.accent),
                    text: (isOnline
                        ? bench.measured[host.id].map { SpeedTestView.mbpsLabel(kbps: $0) } ?? "Tailscale"
                        : SpeedTestView.mbpsLabel(kbps: 0)) + suffix)
            case .lan:
                chip(symbol: "house.fill", tint: .green, text: "LAN" + (isOnline
                    ? bench.measured[host.id].map { " · " + SpeedTestView.mbpsLabel(kbps: $0) } ?? "" : ""))
            case .other:
                EmptyView()
            }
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
