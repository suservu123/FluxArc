// MARK: - PadWeapon
// Trigger effect presets named after weapons. Links: PadHapticDemo.swift, DualSenseTriggerEffect.swift.
public enum PadWeapon: String, CaseIterable, Identifiable {
    case off = "Off"
    case bow = "Bow"
    case machineGun = "Machine gun"
    case shotgun = "Shotgun"
    case flame = "Flamethrower"

    public var id: String { rawValue }

    public var point: Float {
        switch self {
        case .off: 0.35
        case .bow: 0.6
        case .machineGun, .flame: 0.5
        case .shotgun: 0.7
        }
    }

    public var left: DualSenseTriggerEffect {
        switch self {
        case .off: .off
        case .bow, .machineGun, .shotgun: .feedback(start: 0.1, strength: 1)
        case .flame: .feedback(start: 0.2, strength: 0.75)
        }
    }

    public var right: DualSenseTriggerEffect {
        switch self {
        case .off: .off
        case .bow: .slope(start: 0.1, end: 0.9, startStrength: 0.5, endStrength: 1)
        case .machineGun: .vibration(start: point, amplitude: 1, frequency: 11 / 255)
        case .shotgun: .weapon(start: 0.4, end: point, strength: 1)
        case .flame: .vibration(start: point, amplitude: 1, frequency: 40 / 255)
        }
    }

    public var buzz: Float {
        switch self {
        case .machineGun, .flame: point
        default: 2
        }
    }

    public var haptic: HapticDemo? {
        switch self {
        case .off: nil
        case .bow: .bow
        case .machineGun: .machineGun
        case .shotgun: .shotgun
        case .flame: .flame
        }
    }
}
// End: PadWeapon

// MARK: - PadTriggerFire
// Timing of the fire effect.
public struct PadTriggerFire {
    public enum Event: Equatable { case once, loop, stop }
    private var drawn = false, held = false

    public init() {}

    public mutating func step(_ weapon: PadWeapon, pull: Float) -> Event? {
        switch weapon {
        case .bow:
            if pull > weapon.point { drawn = true }
            if drawn, pull < 0.2 { drawn = false; return .once }
        case .shotgun:
            if pull >= weapon.point, !drawn { drawn = true; return .once }
            if pull < 0.3 { drawn = false }
        case .off, .machineGun, .flame:
            if pull >= weapon.point, !held { held = true; return .loop }
            if pull < weapon.point - 0.08, held { held = false; return .stop }
        }
        return nil
    }
}
// End: PadTriggerFire
