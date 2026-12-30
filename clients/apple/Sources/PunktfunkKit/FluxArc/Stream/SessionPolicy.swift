#if os(macOS)
import Foundation
import PunktfunkShared

public enum SessionPolicy {
    public static func apply(
        to settings: inout EffectiveSettings, address: String, defaults: UserDefaults = .standard,
        game: (inout EffectiveSettings) -> Bool? = { _ in nil }
    ) {
        let network = defaults.string(forKey: "clone.networkPolicy").flatMap(NetworkPolicy.init(rawValue:))
        (network ?? .inherited).apply(to: &settings, tailnet: HostRoute.of(address) == .tailnet)
        settings.inheritedLive = settings.live
        if game(&settings) ?? defaults.bool(forKey: "clone.competitive") { settings.prioritizeInput() }
    }
}
#endif
