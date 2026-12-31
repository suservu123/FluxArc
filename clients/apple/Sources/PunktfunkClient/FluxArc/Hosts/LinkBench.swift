import Foundation
import Network
import Observation
import PunktfunkKit
import SwiftUI

#if os(macOS)

// MARK: - LinkBench
// Measures the link speed to a host. Links: LinkSample.swift, HostAddresses.swift, SpeedTestView.swift,
// StoredHost.swift.
@MainActor @Observable
final class LinkBench {
    static let shared = LinkBench()

    private(set) var measured: [UUID: LinkSample] =
        (UserDefaults.standard.data(forKey: "fluxarc.linkSamples"))
            .flatMap { try? JSONDecoder().decode([UUID: LinkSample].self, from: $0) } ?? [:]
    private(set) var network = LinkSample.currentNetwork()
    private let started = Date()
    private let monitor = NWPathMonitor()

    private init() {
        monitor.pathUpdateHandler = { _ in
            let now = LinkSample.currentNetwork()
            Task { @MainActor in if LinkBench.shared.network != now { LinkBench.shared.network = now } }
        }
        monitor.start(queue: .global(qos: .utility))
    }

    func note(_ host: UUID, kbps: Int) {
        guard kbps > 0 else { return }
        measured[host] = LinkSample(kbps: kbps, at: Date(), network: LinkSample.currentNetwork())
        UserDefaults.standard.set(try? JSONEncoder().encode(measured), forKey: "fluxarc.linkSamples")
    }

    func speed(of host: UUID) -> String? {
        guard let sample = measured[host], sample.network == network else { return nil }
        let speed = SpeedTestView.mbpsLabel(kbps: sample.kbps)
        return sample.age(now: Date(), launched: started).map { "\(speed) · \($0)" } ?? speed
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
// End: LinkBench

// MARK: - HostRouteChip
// Chip showing LAN or Tailscale and the speed. Links: TailnetModel.swift, HostRoute.swift,
// StoredHost.swift.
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
                let relay = isOnline && TailnetModel.shared.path(forAddress: host.address) == .relay
                chip(symbol: "circle.grid.3x3.fill", tint: relay || Self.tailscaleDown(isOnline) ? warm : quiet,
                     text: Self.words(host, isOnline: isOnline))
            case .lan:
                chip(symbol: "house.fill", tint: quiet, text: Self.words(host, isOnline: isOnline))
            case .other:
                EmptyView()
            }
        }
        .help((route == .tailnet
            ? "Reached through Tailscale. Direct is a peer-to-peer link; Relay goes through Tailscale's servers and adds delay." : "On your local network, no Tailscale needed")
            + ". A speed with an age (5m, 3h) is from an earlier stream.")
    }

    private let quiet = Color.white.opacity(0.78)
    private let warm = Color(red: 1, green: 0.62, blue: 0.04)

    private static func tailscaleDown(_ isOnline: Bool) -> Bool {
        !isOnline && TailnetModel.shared.badge != .signedIn
    }

    static func words(_ host: StoredHost, isOnline: Bool) -> String {
        let route = HostRoute.of(host.address)
        let label = route.label(speed: isOnline ? LinkBench.shared.speed(of: host.id) : nil)
        guard route == .tailnet else { return label }
        if tailscaleDown(isOnline) {
            return TailnetModel.shared.badge == .working ? "Tailscale connecting…" : "Tailscale off in FluxArc"
        }
        switch isOnline ? TailnetModel.shared.path(forAddress: host.address) : .idle {
        case .direct: return label + " · Direct"
        case .relay: return label + " · Relay"
        default: return label
        }
    }

    private func chip(symbol: String, tint: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: size * 0.85))
            Text(text).font(.system(size: size, weight: .medium)).lineLimit(1)
        }
        .foregroundStyle(tint)
        .fixedSize()
    }
}
// End: HostRouteChip
#endif
