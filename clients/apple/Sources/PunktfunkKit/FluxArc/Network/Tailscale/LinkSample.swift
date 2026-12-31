#if os(macOS)
import Foundation

// MARK: - LinkSample
// A saved speed measurement of a link.
public struct LinkSample: Codable, Equatable, Sendable {
    public let kbps: Int
    public let at: Date
    public let network: String

    public init(kbps: Int, at: Date, network: String) {
        self.kbps = kbps; self.at = at; self.network = network
    }

    public func age(now: Date, launched: Date) -> String? {
        let seconds = max(0, now.timeIntervalSince(at))
        if at >= launched, seconds < 600 { return nil }
        if seconds < 3600 { return "\(max(1, Int(seconds / 60)))m" }
        return seconds < 86_400 ? "\(Int(seconds / 3600))h" : "\(Int(seconds / 86_400))d"
    }

    public static func currentNetwork() -> String {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return "" }
        defer { freeifaddrs(list) }
        var nets = Set<String>()
        for entry in sequence(first: list, next: { $0?.pointee.ifa_next }) {
            guard let entry, let address = entry.pointee.ifa_addr,
                  address.pointee.sa_family == UInt8(AF_INET),
                  String(cString: entry.pointee.ifa_name).hasPrefix("en")
            else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(
                address, socklen_t(address.pointee.sa_len), &host, socklen_t(host.count), nil, 0,
                NI_NUMERICHOST) == 0
            else { continue }
            nets.insert(String(cString: host).split(separator: ".").prefix(3).joined(separator: "."))
        }
        return nets.sorted().joined(separator: ",")
    }
}
// End: LinkSample
#endif
