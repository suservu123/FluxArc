import Darwin

// MARK: - HostAddress
// Parses and classifies a host address.
public enum HostAddress: Equatable, Sendable {
    case v4([UInt8])
    case v6([UInt8])
    case name(String)

    public init(_ text: String) {
        var host = text.lowercased()
        if host.hasPrefix("["), host.hasSuffix("]") { host = String(host.dropFirst().dropLast()) }
        let literal = host.split(separator: "%", maxSplits: 1, omittingEmptySubsequences: false)[0]
        var four = in_addr(), six = in6_addr()
        if inet_pton(AF_INET, host, &four) == 1 {
            self = .v4(withUnsafeBytes(of: &four) { Array($0) })
        } else if inet_pton(AF_INET6, String(literal), &six) == 1 {
            let bytes = withUnsafeBytes(of: &six) { Array($0) }
            let mapped = bytes.prefix(10).allSatisfy { $0 == 0 } && bytes[10] == 0xff && bytes[11] == 0xff
            self = mapped ? .v4(Array(bytes.suffix(4))) : .v6(bytes)
        } else {
            self = .name(host.hasSuffix(".") ? String(host.dropLast()) : host)
        }
    }

    public var isTailnet: Bool {
        switch self {
        case .v4(let b): b[0] == 100 && (64...127).contains(b[1])
        case .v6(let b): b.starts(with: [0xfd, 0x7a, 0x11, 0x5c, 0xa1, 0xe0])
        case .name(let name): name.hasSuffix(".ts.net")
        }
    }

    public var isLocal: Bool {
        if isTailnet { return false }
        switch self {
        case .v4(let b):
            return b[0] == 10 || (b[0], b[1]) == (192, 168) || (b[0], b[1]) == (169, 254)
                || (b[0] == 172 && (16...31).contains(b[1]))
        case .v6(let b):
            return b[0] & 0xfe == 0xfc || (b[0] == 0xfe && b[1] & 0xc0 == 0x80)
        case .name(let name):
            return [".local", ".lan", ".home.arpa"].contains(where: name.hasSuffix)
                || !(name.contains(".") || name.contains(":"))
        }
    }
}
// End: HostAddress
