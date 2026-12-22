// Upscale presets, named and spaced like FSR's quality modes: the stream is `output ÷ factor` and
// the client's MetalFX pass scales it back. The Resolution setting stays the OUTPUT size.
import Foundation

public enum UpscaleQuality: String, CaseIterable, Sendable {
    case off, ultraQuality, quality, balanced, performance

    /// "smart" and "vsr" are removed presets that streamed at 2×; a saved one stays at 2× on MetalFX.
    public init?(rawValue: String) {
        switch rawValue {
        case "off": self = .off
        case "ultraQuality": self = .ultraQuality
        case "quality": self = .quality
        case "balanced": self = .balanced
        case "performance", "smart", "vsr": self = .performance
        default: return nil
        }
    }

    public var factor: Double {
        switch self {
        case .off: 1.0
        case .ultraQuality: 1.3
        case .quality: 1.5
        case .balanced: 1.7
        case .performance: 2.0
        }
    }

    public var label: String {
        switch self {
        case .off: "Off"
        case .ultraQuality: "Ultra Quality (1.3×)"
        case .quality: "Quality (1.5×)"
        case .balanced: "Balanced (1.7×)"
        case .performance: "Performance (2×)"
        }
    }

    public static func stored(_ defaults: UserDefaults = .standard) -> UpscaleQuality {
        defaults.string(forKey: DefaultsKey.upscaleQuality).flatMap(UpscaleQuality.init) ?? .off
    }
}
