#if os(macOS)
import Darwin.C
import Foundation
import Network
import notify
import os
import PunktfunkCore
import Security
import ServiceManagement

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

protocol AirRadioService {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() async throws
}

extension SMAppService: AirRadioService {}

final class AirRadioAccess: @unchecked Sendable {
    private static let log = Logger(subsystem: "io.unom.punktfunk", category: "airdrop")
    private let service: any AirRadioService
    private let oldHelper: () -> Bool
    private let helper: () -> String?
    private let defaults: UserDefaults
    static let helperKey = "fluxarc.airDropHelper"
    private let lock = NSLock()
    private var refused = false

    init(
        service: any AirRadioService, oldHelper: @escaping () -> Bool, helper: @escaping () -> String?,
        defaults: UserDefaults
    ) {
        self.service = service
        self.oldHelper = oldHelper
        self.helper = helper
        self.defaults = defaults
    }

    var permission: AirRadio.Permission {
        switch service.status {
        case .enabled: return .allowed
        case .requiresApproval: return .needsApproval
        case .notRegistered, .notFound:
            if lock.withLock({ refused }) { return .failed }
            if oldHelper() { return .oldHelper }
            return service.status == .notFound ? .failed : .off
        @unknown default: return .failed
        }
    }

    func allow() -> AirRadio.Permission {
        guard permission != .allowed else { return .allowed }
        do {
            try service.register()
            lock.withLock { refused = false }
        } catch {
            lock.withLock { refused = true }
            if permission == .failed { Self.log.error("register the AirDrop helper: \(error, privacy: .public)") }
        }
        if permission != .failed { defaults.set(helper(), forKey: Self.helperKey) }
        return permission
    }

    func renewAfterUpdate() async -> AirRadio.Permission? {
        guard permission == .allowed, let now = helper(), now != defaults.string(forKey: Self.helperKey) else { return nil }
        let removed = await remove()
        guard removed != .allowed else { return removed }
        let renewed = allow()
        Self.log.info("the AirDrop helper changed, registered again: \(String(describing: renewed), privacy: .public)")
        return renewed
    }

    func remove() async -> AirRadio.Permission {
        do { try await service.unregister() } catch {
            Self.log.error("unregister the AirDrop helper: \(error, privacy: .public)")
        }
        lock.withLock { refused = false }
        return permission
    }
}

enum AirRadioHelper {
    static let protocolVersion: UInt64 = 2
    private static let program = Bundle.main.bundleURL
        .appendingPathComponent("Contents/Resources/Radio/io.unom.punktfunk.clone.airdrop")

    static var fingerprint: String? {
        var code: SecStaticCode?, info: CFDictionary?
        guard SecStaticCodeCreateWithPath(program as CFURL, [], &code) == errSecSuccess, let code,
              SecCodeCopySigningInformation(code, [], &info) == errSecSuccess,
              let hash = (info as? [String: Any])?[kSecCodeInfoUnique as String] as? Data
        else { return nil }
        return hash.map { String(format: "%02x", $0) }.joined()
    }

    static func isOurs(_ ready: UInt64) -> Bool {
        guard ready & 0xff == protocolVersion, let pid = pid_t(exactly: ready >> 8), pid > 1 else { return false }
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        var info = proc_bsdshortinfo()
        let size = Int32(MemoryLayout<proc_bsdshortinfo>.size)
        guard proc_pidpath(pid, &path, UInt32(path.count)) > 0,
              proc_pidinfo(pid, PROC_PIDT_SHORTBSDINFO, 0, &info, size) == size, info.pbsi_uid == 0
        else { return false }
        return URL(fileURLWithPath: String(cString: path)).resolvingSymlinksInPath()
            == program.resolvingSymlinksInPath()
    }
}

public final class AirRadioChannel: @unchecked Sendable {
    public static let live = AirRadioChannel(
        space: "io.unom.punktfunk.clone.airdrop",
        enabled: { UserDefaults.standard.bool(forKey: AirRadio.settingKey) }, trusted: AirRadioHelper.isOurs)

    public enum State: Equatable, Sendable {
        case idle, noHelper, waiting, notNeeded, unknownRoute, paused, alreadyOff, noRadio, restoring, pauseFailed, restoreFailed
    }

    private let lock = NSLock()
    private let space: String
    private var hold: Int32 = NOTIFY_TOKEN_INVALID
    private var status: Int32 = NOTIFY_TOKEN_INVALID
    private var ready: Int32 = NOTIFY_TOKEN_INVALID
    private var streams: [ObjectIdentifier: AirRadio.Route] = [:]
    private let enabled: @Sendable () -> Bool
    private let trusted: @Sendable (UInt64) -> Bool
    private var told = false

    init(space: String, enabled: @escaping @Sendable () -> Bool, trusted: @escaping @Sendable (UInt64) -> Bool) {
        self.space = space
        self.enabled = enabled
        self.trusted = trusted
        notify_register_check(space + ".hold", &hold)
        notify_register_check(space + ".status", &status)
        notify_register_dispatch(space + ".ready", &ready, DispatchQueue(label: "fluxarc.airradio.helper")) {
            [weak self] _ in self?.refresh()
        }
        notify_post(space + ".hello")
    }

    deinit { for token in [hold, status, ready] where token != NOTIFY_TOKEN_INVALID { notify_cancel(token) } }

    func begin(_ stream: ObjectIdentifier) { lock.withLock { streams[stream] = .unknown } }

    func set(_ stream: ObjectIdentifier, _ route: AirRadio.Route) {
        lock.withLock {
            guard streams[stream] != nil else { return }
            streams[stream] = route
            tell()
        }
    }

    func end(_ stream: ObjectIdentifier) {
        lock.withLock {
            guard streams.removeValue(forKey: stream) != nil else { return }
            tell()
        }
    }

    public func refresh() { lock.withLock { tell() } }

    private var helperIsOurs: Bool {
        var value: UInt64 = 0
        return notify_get_state(ready, &value) == NOTIFY_STATUS_OK && trusted(value)
    }

    private func tell() {
        let wanted = streams.values.contains(.wifi) && enabled() && helperIsOurs
        guard wanted != told else { return }
        told = wanted
        notify_set_state(hold, wanted ? UInt64(getpid()) : 0)
        notify_post(space + ".hold")
    }

    public var state: State {
        var answer: UInt64 = 0
        notify_get_state(status, &answer)
        let routes = lock.withLock { Array(streams.values) }
        return Self.state(
            answer: answer, helper: helperIsOurs, routes: routes,
            pid: UInt64(getpid()), radioOn: Self.radioIsOn)
    }

    static func state(
        answer: UInt64, helper: Bool, routes: [AirRadio.Route], pid: UInt64, radioOn: Bool?
    ) -> State {
        let code = answer & 0xff
        if answer >> 8 == 0 {
            if code == 7, radioOn == false { return .restoreFailed }
            if helper, code == 5 { return .restoring }
        }
        guard helper else { return .noHelper }
        if !routes.contains(.wifi) {
            return routes.isEmpty ? .idle : routes.contains(.unknown) ? .unknownRoute : .notNeeded
        }
        guard answer >> 8 == pid else { return .waiting }
        switch code {
        case 2: return radioOn == true ? .waiting : .paused
        case 3: return .alreadyOff
        case 4: return .noRadio
        case 6: return .pauseFailed
        default: return .waiting
        }
    }

    private static var radioIsOn: Bool? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return nil }
        defer { freeifaddrs(list) }
        var next = list
        while let item = next?.pointee {
            if String(cString: item.ifa_name) == "awdl0" { return item.ifa_flags & UInt32(IFF_UP) != 0 }
            next = item.ifa_next
        }
        return nil
    }
}
#endif
