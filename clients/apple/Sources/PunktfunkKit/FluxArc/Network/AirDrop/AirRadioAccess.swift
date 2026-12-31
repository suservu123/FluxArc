#if os(macOS)
import Darwin.C
import Foundation
import Network
import notify
import os
import PunktfunkCore
import Security
import ServiceManagement

// MARK: - AirRadioService
// Registers, renews and removes the root helper with macOS. Links: AirRadio.swift.
protocol AirRadioService {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() async throws
}

extension SMAppService: AirRadioService {}

final class AirRadioAccess: @unchecked Sendable {
    private static let log = ClientLog(category: "airdrop")
    private let service: any AirRadioService
    private let oldHelper: () -> Bool
    private let helper: () -> String?
    private let defaults: UserDefaults
    private let retryDelays: [Duration]
    static let helperKey = "fluxarc.airDropHelper"
    private let lock = NSLock()
    private var refused = false
    private var turnedOff = false

    init(
        service: any AirRadioService, oldHelper: @escaping () -> Bool, helper: @escaping () -> String?,
        defaults: UserDefaults, retryDelays: [Duration] = [.seconds(1), .seconds(3)]
    ) {
        self.service = service
        self.oldHelper = oldHelper
        self.helper = helper
        self.defaults = defaults
        self.retryDelays = retryDelays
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
        lock.withLock { turnedOff = false }
        return register()
    }

    private func register() -> AirRadio.Permission {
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
        let known = defaults.string(forKey: Self.helperKey), before = permission
        let registered = before == .allowed || before == .needsApproval
        guard registered || known != nil && before != .oldHelper, let now = helper(), now != known else { return nil }
        if registered {
            let removed = await unregister()
            guard !lock.withLock({ turnedOff }) else { return nil }
            guard removed != .allowed, removed != .needsApproval else { return removed }
        }
        var renewed = register()
        for delay in retryDelays where renewed == .failed {
            try? await Task.sleep(for: delay)
            guard !lock.withLock({ turnedOff }) else { return nil }
            renewed = register()
        }
        guard !lock.withLock({ turnedOff }) else {
            _ = await unregister()
            return nil
        }
        defaults.set(now, forKey: Self.helperKey)
        Self.log.info("the AirDrop helper changed, registered again: \(String(describing: renewed), privacy: .public)")
        return renewed
    }

    func remove() async -> AirRadio.Permission {
        lock.withLock { turnedOff = true }
        return await unregister()
    }

    private func unregister() async -> AirRadio.Permission {
        do { try await service.unregister() } catch {
            Self.log.error("unregister the AirDrop helper: \(error, privacy: .public)")
        }
        lock.withLock { refused = false }
        return permission
    }
}
// End: AirRadioService
#endif
