import Foundation

// MARK: - LiveSettings
// Settings that may change during a stream. Links: UpscaleQuality.swift, EffectiveSettings.swift.
public struct LiveSettings: Equatable, Sendable {
    public var upscaler: Upscaler
    public var sharpness: Double
    public var allowVRR: Bool
    public var rumbleStrength: Double?
    public var triggerStrength: Double?
}

extension EffectiveSettings {
    public var live: LiveSettings {
        get {
            LiveSettings(upscaler: upscaler, sharpness: sharpness, allowVRR: allowVRR,
                         rumbleStrength: rumbleStrength, triggerStrength: triggerStrength)
        }
        set {
            upscaler = newValue.upscaler
            sharpness = newValue.sharpness
            allowVRR = newValue.allowVRR
            rumbleStrength = newValue.rumbleStrength
            triggerStrength = newValue.triggerStrength
        }
    }
}
// End: LiveSettings
