import Foundation

// MARK: - Upscaler
// Upscaler choice and sharpness. Links: DefaultsKeys.swift, EffectiveSettings.swift, RenderScale.swift.
public enum Upscaler: String, CaseIterable, Sendable {
    case metalFX, anime4K, anime4KS

    public static let key = "fluxarc.upscaler"

    public var label: String {
        switch self {
        case .metalFX: "MetalFX"
        case .anime4K: "Anime4K"
        case .anime4KS: "Anime4K S"
        }
    }

    public static func stored(_ defaults: UserDefaults = .standard) -> Upscaler {
        defaults.string(forKey: key).flatMap(Upscaler.init) ?? .metalFX
    }

    public func fits(width: Int, height: Int, hz: Double) -> Bool {
        self != .anime4K || hz <= 60.5 || width * height <= 6_000_000
    }

    public static let sharpnessKey = "fluxarc.sharpness"

    public static func storedSharpness(_ defaults: UserDefaults = .standard) -> Double {
        min(max(defaults.object(forKey: sharpnessKey) as? Double ?? 0, 0), 1)
    }
}

public enum UpscaleQuality: String, CaseIterable, Sendable {
    case off, ultraQuality, quality, balanced, performance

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

    public var name: String { label.components(separatedBy: " (")[0] }

    public static func stored(_ defaults: UserDefaults = .standard) -> UpscaleQuality {
        defaults.string(forKey: DefaultsKey.upscaleQuality).flatMap(UpscaleQuality.init) ?? .off
    }
}

#if os(macOS)
extension EffectiveSettings {
    public func fixedUpscaleOutput(decodedWidth: Int, decodedHeight: Int) -> (width: UInt32, height: UInt32)? {
        guard !matchWindow, upscaleQuality != .off, width > 0, height > 0 else { return nil }
        let expected = streamPicture(native: (width, height, 60))
        guard decodedWidth == Int(expected.width), decodedHeight == Int(expected.height) else { return nil }
        let target = RenderScale.apply(baseWidth: width, baseHeight: height, scale: renderScale, maxDimension: 8192)
        guard target.width > expected.width, target.height > expected.height else { return nil }
        return target
    }
}
// End: Upscaler
#endif
