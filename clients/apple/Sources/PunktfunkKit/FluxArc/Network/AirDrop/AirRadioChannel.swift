#if os(macOS)
import Darwin.C
import Foundation
import Network
import notify
import os
import PunktfunkCore
import Security
import ServiceManagement

// MARK: - AirRadioChannel
// Orders the pause over Darwin notifications that native/radio/radio.c listens to. Links: AirRadio.swift,
// AirRadioHelper.swift.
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
// End: AirRadioChannel
#endif
