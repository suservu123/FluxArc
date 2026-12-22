// TailnetNode.swift — an in-process Tailscale node (tsnet, userspace networking).
//
// The app joins your tailnet by itself: no Tailscale.app, no VPN profile, no Network Extension
// (those need a paid Apple Developer entitlement). It is a plain library inside the sandbox.
// This type only runs the node and reads its status (login link, own addresses, peers);
// routing the stream through it is a separate step.
#if os(macOS)
import Foundation
import CTailscale

public final class TailnetNode: @unchecked Sendable {
    public struct Peer: Identifiable, Hashable, Sendable {
        public var id: String { dnsName.isEmpty ? name : dnsName }
        public let name: String
        public let dnsName: String
        public let ips: [String]
        public let online: Bool
        public let os: String
        /// How packets reach this device right now. Only known once traffic has flowed.
        public let path: Path
        public enum Path: Sendable { case direct, relay, idle }
        /// The address to put in "Add host": the MagicDNS name when there is one, else the IPv4.
        public var address: String {
            let dns = dnsName.hasSuffix(".") ? String(dnsName.dropLast()) : dnsName
            return dns.isEmpty ? (ips.first(where: { !$0.contains(":") }) ?? ips.first ?? name) : dns
        }
    }

    public struct Status: Sendable {
        /// Tailscale's backend state: NoState, NeedsLogin, Starting, Running, Stopped…
        public let state: String
        /// Set while the node waits for you to sign in: open it in a browser.
        public let authURL: URL?
        public let selfName: String?
        public let selfIPs: [String]
        public let peers: [Peer]
        public var isRunning: Bool { state == "Running" }
    }

    public static let shared = TailnetNode()

    private let lock = NSLock()
    private var handle: Int32 = -1

    public var isStarted: Bool { lock.withLock { handle >= 0 } }

    /// Starts the node (idempotent). `stateDir` keeps the node's key, so you sign in once.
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

    /// The node's current status, or nil when it is not started or the call fails.
    public func status() -> Status? {
        let sd = lock.withLock { handle }
        guard sd >= 0 else { return nil }
        var raw: UnsafeMutablePointer<CChar>?
        guard tailscale_status_json(sd, &raw) == 0, let raw else { return nil }
        defer { free(raw) }
        return Self.parse(Data(bytes: raw, count: strlen(raw)))
    }

    public func stop() {
        let sd = lock.withLock { () -> Int32 in defer { handle = -1 }; return handle }
        if sd >= 0 { _ = tailscale_close(sd) }
    }

    /// A loopback UDP port that relays to `address` ("host:port", IPv6 in brackets) over the
    /// tailnet. The core dials 127.0.0.1:`port` as it would any host; QUIC and media share it.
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
        return Bridge(port: UInt16(truncatingIfNeeded: port), handle: h)
    }

    public func closeBridge(_ bridge: Bridge) { _ = tailscale_udp_bridge_close(bridge.handle) }

    // MARK: - Internals

    private static func message(_ sd: Int32) -> String {
        var buf = [CChar](repeating: 0, count: 512)
        _ = tailscale_errmsg(sd, &buf, buf.count)
        return String(cString: buf)
    }

    // The slice of ipnstate.Status we read; every field is optional so a newer Tailscale that
    // adds or drops one never breaks decoding.
    private struct Raw: Decodable {
        struct Node: Decodable {
            let HostName: String?
            let DNSName: String?
            let TailscaleIPs: [String]?
            let Online: Bool?
            let OS: String?
            /// ipnstate: the direct UDP endpoint in use; empty until a direct path is established.
            let CurAddr: String?
            /// ipnstate: the home relay (DERP) region; set whether or not the relay carries traffic.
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
            // The machine name Tailscale's admin shows is the first label of the DNS name. The
            // reported HostName is wrong on iOS ("localhost") and ignores renames made in the admin.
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

public enum TailnetError: Error, LocalizedError {
    case failed(String)
    public var errorDescription: String? {
        if case .failed(let why) = self { return why.isEmpty ? "Tailscale failed to start" : why }
        return nil
    }
}
#endif

/// Where a connection to `host:port` actually dials. On the tailnet, with the app's node
/// running, that is a loopback port bridged into the tailnet; anywhere else it is `nil` and the
/// caller dials the host directly. One route per connection: the bridge replies to whoever
/// sent last, so two sockets must not share one.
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

    /// A route for `host:port`, or nil: not a tailnet address, the node is not running, or the
    /// bridge could not be made (the caller then dials directly, which still works when the
    /// system has its own Tailscale).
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

    /// 100.64.0.0/10, fd7a:115c:a1e0::/48, or a MagicDNS name.
    public static func isTailnetAddress(_ host: String) -> Bool {
        let h = host.lowercased()
        if h.hasSuffix(".ts.net") || h.hasSuffix(".ts.net.") { return true }
        if h.hasPrefix("fd7a:115c:a1e0:") { return true }
        let o = h.split(separator: ".").compactMap { UInt8($0) }
        return o.count == 4 && o[0] == 100 && (64...127).contains(o[1])
    }
}
