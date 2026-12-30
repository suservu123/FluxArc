import Foundation
import PunktfunkShared

public enum HostRoute: Sendable {
    case tailnet, lan, other

    public static func of(_ address: String) -> HostRoute {
        let host = HostAddress(address)
        return host.isTailnet ? .tailnet : host.isLocal ? .lan : .other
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
