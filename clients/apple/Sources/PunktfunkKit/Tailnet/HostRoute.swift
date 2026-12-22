// How this Mac reaches a saved host, read from its address alone: through the tailnet, over the
// local network, or somewhere else (a public address or an unknown name).

import Foundation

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
        // A bare name ("pc") resolves on the local network; a dotted one is a public name.
        return a.contains(".") || a.contains(":") ? .other : .lan
    }
}
