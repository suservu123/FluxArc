import Foundation
import PunktfunkShared

public enum HostRoute: Sendable {
    case tailnet, lan, other

    public static func of(_ address: String) -> HostRoute {
        let a = address.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        if TailnetRoute.isTailnetAddress(a) { return .tailnet }
        if a.hasSuffix(".local") || a.hasSuffix(".lan") || a.hasSuffix(".home.arpa") { return .lan }
        if a.hasPrefix("fe80:") || a.hasPrefix("fc") || a.hasPrefix("fd") { return .lan }
        let o = a.split(separator: ".").compactMap { UInt8($0) }
        if o.count == 4 {
            switch (o[0], o[1]) {
            case (10, _), (192, 168), (169, 254): return .lan
            case (172, 16...31): return .lan
            default: return .other
            }
        }
        return a.contains(".") || a.contains(":") ? .other : .lan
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
