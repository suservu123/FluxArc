#if os(macOS)
import Foundation
import PunktfunkShared

// MARK: - SessionPolicy
// Applies network policy, game overrides and Competitive to a session. Links: HostRoute.swift,
// StreamPolicy.swift, EffectiveSettings.swift.
public enum SessionPolicy {
    public static func apply(
        to settings: inout EffectiveSettings, address: String, defaults: UserDefaults = .standard,
        game: (inout EffectiveSettings) -> Bool? = { _ in nil }
    ) {
        // Link: "clone.networkPolicy" is also used in StreamPolicySection.swift.
        let network = defaults.string(forKey: "clone.networkPolicy").flatMap(NetworkPolicy.init(rawValue:))
        (network ?? .inherited).apply(to: &settings, tailnet: HostRoute.of(address) == .tailnet)
        settings.inheritedLive = settings.live
        // Link: "clone.competitive" is also used in DisplaySleepGuard.swift, HostQuick.swift, SettingsView.swift.
        if game(&settings) ?? defaults.bool(forKey: "clone.competitive") { settings.prioritizeInput() }
    }
}
// End: SessionPolicy
#endif
