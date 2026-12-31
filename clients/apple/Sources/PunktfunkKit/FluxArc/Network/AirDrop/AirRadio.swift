#if os(macOS)
import Darwin.C
import Foundation
import Network
import notify
import os
import PunktfunkCore
import Security
import ServiceManagement

// MARK: - AirRadio
// Entry point of the AirDrop pause: permission, start and stop. Links: AirRadioChannel.swift,
// AirRadioAccess.swift, AirRadioHelper.swift.
public final class AirRadio: @unchecked Sendable {
    public static let settingKey = "fluxarc.pauseAirDrop"
    public static let askedKey = "fluxarc.askedToPauseAirDrop"

    public enum Permission: Equatable { case off, oldHelper, needsApproval, allowed, failed }

    private static let access = AirRadioAccess(
        service: SMAppService.daemon(plistName: "io.unom.punktfunk.clone.airdrop.plist"),
        oldHelper: { FileManager.default.fileExists(atPath: "/Library/LaunchDaemons/io.unom.punktfunk.clone.radio.plist") },
        helper: { AirRadioHelper.fingerprint }, defaults: .standard)

    public static var permission: Permission { access.permission }

    public static func allow() -> Permission {
        let permission = access.allow()
        if permission == .needsApproval { SMAppService.openSystemSettingsLoginItems() }
        AirRadioChannel.live.refresh()
        return permission
    }

    public static func renewAfterUpdate() async -> Permission? {
        guard let permission = await access.renewAfterUpdate() else { return nil }
        AirRadioChannel.live.refresh()
        return permission
    }

    public static func shouldAsk(pause: Bool, asked: Bool, owed: Bool, permission: Permission) -> Bool {
        guard pause else { return !asked }
        return permission == .oldHelper || permission == .off || owed && permission != .allowed
    }

    public static func remove() async -> Permission {
        AirRadioChannel.live.refresh()
        return await access.remove()
    }

    public enum Link: Sendable { case wifi, wired, other }

    public enum Route: Sendable { case wifi, elsewhere, unknown }

    static func route(host: Link, outward: Link, physical: Set<Link>) -> Route {
        for link in [host, outward] where link != .other { return link == .wifi ? .wifi : .elsewhere }
        let known = physical.subtracting([.other])
        guard known.count == 1 else { return .unknown }
        return known.contains(.wifi) ? .wifi : .elsewhere
    }

    private static func link(toward address: String?) -> Link {
        var kind: UInt8 = 0, mbps: UInt32 = 0
        if let address {
            // Link: calls Rust in crates/client/punktfunk-ffi/src/connection/connect.rs.
            _ = address.withCString { punktfunk_local_link_facts($0, &kind, &mbps) }
        } else {
            _ = punktfunk_local_link_facts(nil, &kind, &mbps)
        }
        switch Int32(kind) {
        case Int32(PUNKTFUNK_IFACE_KIND_ETHERNET): return .wired
        case Int32(PUNKTFUNK_IFACE_KIND_WIFI): return .wifi
        default: return .other
        }
    }

    private let channel: AirRadioChannel
    private let monitor = NWPathMonitor()

    public convenience init(address: String, bridged: Bool) {
        self.init(channel: .live) { physical in
            Self.route(
                host: bridged ? .other : Self.link(toward: address), outward: Self.link(toward: nil),
                physical: physical)
        }
        monitor.start(queue: DispatchQueue(label: "fluxarc.airradio", qos: .utility))
    }

    init(channel: AirRadioChannel, route: @escaping @Sendable (Set<Link>) -> Route) {
        self.channel = channel
        let id = ObjectIdentifier(self)
        channel.begin(id)
        monitor.pathUpdateHandler = { path in
            channel.set(id, path.status != .satisfied ? .unknown : route(Set(path.availableInterfaces.map {
                switch $0.type {
                case .wifi: .wifi
                case .wiredEthernet: .wired
                default: .other
                }
            })))
        }
    }

    public func stop() {
        monitor.cancel()
        channel.end(ObjectIdentifier(self))
    }

    deinit { stop() }
}
// End: AirRadio
#endif
