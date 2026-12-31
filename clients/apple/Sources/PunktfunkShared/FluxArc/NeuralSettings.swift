import Foundation

// MARK: - NeuralMode
// Filter mode and strength settings.
public enum NeuralMode: String, CaseIterable, Sendable {
    case off, performance, balanced, quality, auto

    public var label: String {
        switch self {
        case .off: "Off"
        case .performance: "Performance"
        case .balanced: "Balanced"
        case .quality: "Quality"
        case .auto: "Auto"
        }
    }

    public func fitting(width: Int) -> NeuralMode {
        guard self == .auto else { return self }
        return width > 2560 ? .performance : width > 1920 ? .balanced : .quality
    }
}

public struct NeuralSettings: Equatable, Sendable {
    public var mode = NeuralMode.off
    public var strength = 1.2
    public var characterDetail = 0.5
    public var stability = 0.6
    public var adaptive = true
    public var debugOverlay = false

    public init() {}

    public static let modeKey = "fluxarc.neural.mode"
    public static let strengthKey = "fluxarc.neural.strength"
    public static let characterKey = "fluxarc.neural.character"
    public static let stabilityKey = "fluxarc.neural.stability"
    public static let adaptiveKey = "fluxarc.neural.adaptive"
    public static let debugKey = "fluxarc.neural.debug"

    public static func stored(_ defaults: UserDefaults = .standard) -> NeuralSettings {
        var settings = NeuralSettings()
        func share(_ key: String, _ fallback: Double, upTo most: Double = 1) -> Double {
            min(max(defaults.object(forKey: key) as? Double ?? fallback, 0), most)
        }
        settings.mode = defaults.string(forKey: modeKey).flatMap(NeuralMode.init) ?? .off
        settings.strength = share(strengthKey, settings.strength, upTo: 2)
        settings.characterDetail = share(characterKey, settings.characterDetail)
        settings.stability = share(stabilityKey, settings.stability)
        settings.adaptive = defaults.object(forKey: adaptiveKey) as? Bool ?? settings.adaptive
        settings.debugOverlay = defaults.bool(forKey: debugKey)
        return settings
    }
}
// End: NeuralMode
