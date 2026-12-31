#if os(macOS)
import Foundation
import PunktfunkShared
import CTailscale

// MARK: - TailnetNode
// Tailscale inside the app: status and port forwarding.
public final class TailnetNode: @unchecked Sendable {
    public struct Peer: Identifiable, Hashable, Sendable {
        public var id: String { dnsName.isEmpty ? name : dnsName }
        public let name: String
        public let dnsName: String
        public let ips: [String]
        public let online: Bool
        public let os: String
        public let path: Path
        public enum Path: Sendable { case direct, relay, idle }
        public var address: String {
            let dns = dnsName.hasSuffix(".") ? String(dnsName.dropLast()) : dnsName
            return dns.isEmpty ? (ips.first(where: { !$0.contains(":") }) ?? ips.first ?? name) : dns
        }
    }

    public struct Status: Sendable {
        public let state: String
        public let authURL: URL?
        public let selfName: String?
        public let selfIPs: [String]
        public let peers: [Peer]
        public var isRunning: Bool { state == "Running" }
        #if DEBUG
        public static let demo = Status(
            state: "Running", authURL: nil, selfName: "demo-mac", selfIPs: ["100.64.0.1"],
            peers: [("gaming-pc", true, Peer.Path.direct), ("living-room", true, .relay), ("old-laptop", false, .idle)]
                .enumerated().map { i, p in
                    Peer(name: p.0, dnsName: p.0 + ".example.ts.net", ips: ["100.64.0.\(i + 7)"], online: p.1, os: "windows", path: p.2)
                })
        #endif
    }

    public static let shared = TailnetNode()

    private let lock = NSLock()
    private var handle: Int32 = -1
    private var bridges = Set<Int32>()
    private var selfIP: String?
    private var generationCount: UInt64 = 0

    public var generation: UInt64 { lock.withLock { generationCount } }

    static func replaces(_ old: String?, state: String, ip: String?) -> Bool {
        guard let old else { return false }
        return state == "NeedsLogin" || (state == "Running" && ip != nil && ip != old)
    }

    private func dropBridges() {
        let open = lock.withLock { () -> Set<Int32> in
            defer { bridges = []; generationCount &+= 1 }
            return bridges
        }
        for h in open { _ = tailscale_udp_bridge_close(h) }
    }

    public var isStarted: Bool { lock.withLock { handle >= 0 } }

    public func start(stateDir: URL, hostname: String = "punktfunk-mac") throws {
        try lock.withLock {
            guard handle < 0 else { return }
            try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)
            let sd = tailscale_new()
            guard sd >= 0 else { throw TailnetError.failed("tailscale_new") }
            guard tailscale_set_dir(sd, stateDir.path) == 0,
                  tailscale_set_hostname(sd, hostname) == 0,
                  tailscale_start(sd) == 0
            else {
                let why = Self.message(sd)
                _ = tailscale_close(sd)
                throw TailnetError.failed(why)
            }
            handle = sd
        }
    }

    public func status() -> Status? {
        let sd = lock.withLock { handle }
        guard sd >= 0 else { return nil }
        var raw: UnsafeMutablePointer<CChar>?
        guard tailscale_status_json(sd, &raw) == 0, let raw else { return nil }
        defer { free(raw) }
        let status = Self.parse(Data(bytes: raw, count: strlen(raw)))
        if let status {
            let ip = status.selfIPs.first
            let changed = lock.withLock { () -> Bool in
                let changed = Self.replaces(selfIP, state: status.state, ip: ip)
                if changed { selfIP = nil }
                if status.isRunning, let ip { selfIP = ip }
                return changed
            }
            if changed { dropBridges() }
        }
        return status
    }

    public func stop() {
        dropBridges()
        lock.withLock { selfIP = nil }
        let sd = lock.withLock { () -> Int32 in defer { handle = -1 }; return handle }
        if sd >= 0 { _ = tailscale_close(sd) }
    }

    public struct Bridge: Sendable {
        public let port: UInt16
        fileprivate let handle: Int32
    }

    public func bridge(to address: String) throws -> Bridge {
        let sd = lock.withLock { handle }
        guard sd >= 0 else { throw TailnetError.failed("the tailnet node is not started") }
        var port: Int32 = 0, h: Int32 = 0
        guard tailscale_udp_bridge(sd, address, &port, &h) == 0, port > 0 else {
            throw TailnetError.failed(Self.message(sd))
        }
        lock.withLock { _ = bridges.insert(h) }
        return Bridge(port: UInt16(truncatingIfNeeded: port), handle: h)
    }

    public func closeBridge(_ bridge: Bridge) {
        guard lock.withLock({ bridges.remove(bridge.handle) }) != nil else { return }
        _ = tailscale_udp_bridge_close(bridge.handle)
    }

    private static func message(_ sd: Int32) -> String {
        var buf = [CChar](repeating: 0, count: 512)
        _ = tailscale_errmsg(sd, &buf, buf.count)
        return String(cString: buf)
    }

    private struct Raw: Decodable {
        struct Node: Decodable {
            let HostName: String?
            let DNSName: String?
            let TailscaleIPs: [String]?
            let Online: Bool?
            let OS: String?
            let CurAddr: String?
            let Relay: String?
            let Active: Bool?
        }
        let BackendState: String?
        let AuthURL: String?
        let `Self`: Node?
        let Peer: [String: Node]?
    }

    private static func label(of dns: String?) -> String? {
        guard let first = dns?.split(separator: ".").first, !first.isEmpty else { return nil }
        return String(first)
    }

    static func parse(_ data: Data) -> Status? {
        guard let raw = try? JSONDecoder().decode(Raw.self, from: data) else { return nil }
        let peers = (raw.Peer ?? [:]).values.map {
            Peer(name: Self.label(of: $0.DNSName) ?? $0.HostName ?? "", dnsName: $0.DNSName ?? "",
                 ips: $0.TailscaleIPs ?? [],
                 online: $0.Online ?? false, os: $0.OS ?? "",
                 path: ($0.CurAddr ?? "").isEmpty
                     ? (($0.Active ?? false) && !($0.Relay ?? "").isEmpty ? .relay : .idle)
                     : .direct)
        }.sorted { ($0.online ? 0 : 1, $0.name.lowercased()) < ($1.online ? 0 : 1, $1.name.lowercased()) }
        return Status(
            state: raw.BackendState ?? "NoState",
            authURL: (raw.AuthURL).flatMap { $0.isEmpty ? nil : URL(string: $0) },
            selfName: raw.Self?.HostName, selfIPs: raw.Self?.TailscaleIPs ?? [], peers: peers)
    }
}
// End: TailnetNode

// MARK: - TailnetError
// Errors of the node.
public enum TailnetError: Error, LocalizedError {
    case failed(String)
    public var errorDescription: String? {
        if case .failed(let why) = self { return why.isEmpty ? "Tailscale failed to start" : why }
        return nil
    }
}
// End: TailnetError
#endif

// MARK: - GenerationCache
// Cache that is dropped when the node restarts.
struct GenerationCache<Value> {
    private var entries: [String: (generation: UInt64, value: Value)] = [:]

    mutating func value(for key: String, generation: UInt64, make: () -> Value?) -> Value? {
        if let hit = entries[key], hit.generation == generation { return hit.value }
        entries[key] = nil
        guard let value = make() else { return nil }
        entries[key] = (generation, value)
        return value
    }

    mutating func forget(_ key: String) { entries[key] = nil }
}
// End: GenerationCache

// MARK: - TailnetRoute
// Turns a tailnet address into a local forwarded port. Links: HostAddress.swift.
public final class TailnetRoute: @unchecked Sendable {
    public let host: String
    public let port: UInt16
    private let onClose: @Sendable () -> Void
    private let lock = NSLock()
    private var closed = false

    private init(port: UInt16, onClose: @escaping @Sendable () -> Void) {
        host = "127.0.0.1"
        self.port = port
        self.onClose = onClose
    }

    public func close() {
        let first = lock.withLock { () -> Bool in defer { closed = true }; return !closed }
        if first { onClose() }
    }

    deinit { close() }

    public static func begin(host: String, port: UInt16) -> TailnetRoute? {
        #if os(macOS)
        guard isTailnetAddress(host), TailnetNode.shared.status()?.isRunning == true else { return nil }
        let target = host.contains(":") ? "[\(host)]:\(port)" : "\(host):\(port)"
        guard let bridge = try? TailnetNode.shared.bridge(to: target) else { return nil }
        return TailnetRoute(port: bridge.port) { TailnetNode.shared.closeBridge(bridge) }
        #else
        return nil
        #endif
    }

    public static func isTailnetAddress(_ host: String) -> Bool {
        HostAddress(host).isTailnet
    }
}
// End: TailnetRoute
