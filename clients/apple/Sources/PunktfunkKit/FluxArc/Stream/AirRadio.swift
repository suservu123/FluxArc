#if os(macOS)
import Darwin.C
import Foundation
import Network
import notify
import PunktfunkCore
import ServiceManagement

public final class AirRadio: @unchecked Sendable {
    public static let settingKey = "fluxarc.pauseAirDrop"
    public static let askedKey = "fluxarc.askedToPauseAirDrop"

    public enum Permission: Equatable { case off, needsApproval, allowed, failed }

    private static let service = SMAppService.daemon(plistName: "io.unom.punktfunk.clone.airdrop.plist")

    public static var permission: Permission {
        switch service.status {
        case .enabled: return .allowed
        case .requiresApproval: return .needsApproval
        case .notRegistered: return .off
        case .notFound: return .failed
        @unknown default: return .failed
        }
    }

    public static func allow() -> Permission {
        if permission != .allowed { try? service.register() }
        if permission == .needsApproval { SMAppService.openSystemSettingsLoginItems() }
        return permission
    }

    public static func remove() async -> Permission {
        AirRadioChannel.live.releaseAll()
        try? await service.unregister()
        return permission
    }

    public enum Link: Sendable { case wifi, wired, other }

    static func needsPause(direct: Link, physical: [Link]) -> Bool {
        if direct != .other { return direct == .wifi }
        return (physical.first { $0 != .other } ?? .wifi) == .wifi
    }

    private let channel: AirRadioChannel
    private let monitor = NWPathMonitor()

    public convenience init(address: String, bridged: Bool) {
        self.init(channel: .live) { physical in
            var kind: UInt8 = 0, mbps: UInt32 = 0
            if !bridged { _ = address.withCString { punktfunk_local_link_facts($0, &kind, &mbps) } }
            let direct: Link = switch Int32(kind) {
            case Int32(PUNKTFUNK_IFACE_KIND_ETHERNET): .wired
            case Int32(PUNKTFUNK_IFACE_KIND_WIFI): .wifi
            default: .other
            }
            return Self.needsPause(direct: direct, physical: physical)
        }
        monitor.start(queue: DispatchQueue(label: "fluxarc.airradio", qos: .utility))
    }

    init(channel: AirRadioChannel, needed: @escaping @Sendable ([Link]) -> Bool) {
        self.channel = channel
        let id = ObjectIdentifier(self)
        channel.begin(id)
        monitor.pathUpdateHandler = { path in
            channel.set(id, needed(path.availableInterfaces.map {
                switch $0.type {
                case .wifi: .wifi
                case .wiredEthernet: .wired
                default: .other
                }
            }))
        }
    }

    public func stop() {
        monitor.cancel()
        channel.end(ObjectIdentifier(self))
    }

    deinit { stop() }
}

public final class AirRadioChannel: @unchecked Sendable {
    public static let live = AirRadioChannel(space: "io.unom.punktfunk.clone.radio")

    public enum State: Equatable, Sendable {
        case idle, noHelper, waiting, notNeeded, paused, alreadyOff, noRadio, restoring, pauseFailed, restoreFailed
    }

    private let lock = NSLock()
    private let space: String
    private var hold: Int32 = NOTIFY_TOKEN_INVALID
    private var status: Int32 = NOTIFY_TOKEN_INVALID
    private var ready: Int32 = NOTIFY_TOKEN_INVALID
    private var streams: [ObjectIdentifier: Bool] = [:]
    private var told = false

    init(space: String) {
        self.space = space
        notify_register_check(space + ".hold", &hold)
        notify_register_check(space + ".status", &status)
        notify_register_check(space + ".ready", &ready)
    }

    deinit { for token in [hold, status, ready] where token != NOTIFY_TOKEN_INVALID { notify_cancel(token) } }

    func begin(_ stream: ObjectIdentifier) { lock.withLock { streams[stream] = false } }

    func set(_ stream: ObjectIdentifier, _ needed: Bool) {
        lock.withLock {
            guard streams[stream] != nil else { return }
            streams[stream] = needed
            tell()
        }
    }

    func end(_ stream: ObjectIdentifier) {
        lock.withLock {
            guard streams.removeValue(forKey: stream) != nil else { return }
            tell()
        }
    }

    func releaseAll() {
        lock.withLock {
            streams = [:]
            tell()
        }
    }

    private func tell() {
        let wanted = streams.values.contains(true)
        guard wanted != told else { return }
        told = wanted
        notify_set_state(hold, wanted ? UInt64(getpid()) : 0)
        notify_post(space + ".hold")
    }

    public var state: State {
        var answer: UInt64 = 0, helper: UInt64 = 0
        notify_get_state(status, &answer)
        notify_get_state(ready, &helper)
        let (wanted, streaming) = lock.withLock { (told, !streams.isEmpty) }
        return Self.state(
            answer: answer, helper: helper == 1, wanted: wanted, streaming: streaming,
            pid: UInt64(getpid()), radioOn: Self.radioIsOn)
    }

    static func state(
        answer: UInt64, helper: Bool, wanted: Bool, streaming: Bool, pid: UInt64, radioOn: Bool?
    ) -> State {
        let code = answer & 0xff
        if !wanted {
            switch code {
            case 5: return .restoring
            case 7: return .restoreFailed
            default: return streaming ? .notNeeded : helper ? .idle : .noHelper
            }
        }
        guard helper else { return .noHelper }
        guard code != 0 else { return radioOn == false ? .paused : .waiting }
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
