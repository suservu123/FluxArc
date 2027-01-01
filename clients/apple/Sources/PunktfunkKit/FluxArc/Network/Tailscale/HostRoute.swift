import Foundation
import PunktfunkShared

// MARK: - HostRoute
// Says whether a host is reached over LAN or Tailscale. Links: HostAddress.swift, HostAddresses.swift,
// WakePolicy.swift.
public enum HostRoute: Sendable {
    case tailnet, lan, other

    public static func of(_ address: String) -> HostRoute {
        let host = HostAddress(address)
        return host.isTailnet ? .tailnet : host.isLocal ? .lan : .other
    }

    public func label(speed: String?) -> String {
        switch self {
        case .tailnet: speed ?? "Tailscale"
        case .lan: speed.map { "LAN · " + $0 } ?? "LAN"
        case .other: speed ?? ""
        }
    }

    public func promisesWake(_ macs: [String], autoWake: Bool) -> Bool {
        self == .lan && WakePolicy.autoWakes(macs, autoWake: autoWake)
    }

    public static func connectTitle(online: Bool, wakes: Bool) -> String {
        String(localized: online ? L10n.commonConnect : wakes ? L10n.appleFluxWakeAndConnect : L10n.appleFluxTryConnect)
    }

    public static func lanFirst(
        _ order: (first: [HostEndpoint], rest: [HostEndpoint])
    ) -> (first: [HostEndpoint], rest: [HostEndpoint]) {
        guard order.first.contains(where: { of($0.address) == .tailnet }) else { return order }
        let lan = order.rest.filter { of($0.address) == .lan }
        let first = lan + order.first.filter { !lan.contains($0) }
        return (
            first.filter { of($0.address) != .tailnet } + first.filter { of($0.address) == .tailnet },
            order.rest.filter { !lan.contains($0) })
    }
}
// End: HostRoute
