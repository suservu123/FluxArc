import Foundation

// MARK: - PadProfile
// One controller profile: button mapping and strengths. Links: GamepadWire.swift, GamepadCapture.swift.
public struct PadProfile: Codable, Equatable, Identifiable {
    public let id: UUID
    public var name: String
    public var deadzone: Float
    public var sensitivity: Float
    private var swaps: [UInt32: UInt32] = [:]

    public init(name: String, deadzone: Float = 0, sensitivity: Float = 1) {
        id = UUID()
        self.name = name
        self.deadzone = deadzone
        self.sensitivity = sensitivity
    }

    public static let buttons: [(bit: UInt32, label: String)] = [
        (GamepadWire.a, "A"), (GamepadWire.b, "B"), (GamepadWire.x, "X"), (GamepadWire.y, "Y"),
        (GamepadWire.leftShoulder, "LB"), (GamepadWire.rightShoulder, "RB"),
        (GamepadWire.leftStickClick, "L3"), (GamepadWire.rightStickClick, "R3"),
        (GamepadWire.dpadUp, "D-pad ↑"), (GamepadWire.dpadDown, "D-pad ↓"),
        (GamepadWire.dpadLeft, "D-pad ←"), (GamepadWire.dpadRight, "D-pad →"),
        (GamepadWire.start, "Start"), (GamepadWire.back, "Back"),
        (GamepadWire.paddle1, "R4"), (GamepadWire.paddle2, "L4"),
        (GamepadWire.paddle3, "R5"), (GamepadWire.paddle4, "L5")
    ]

    public func output(for bit: UInt32) -> UInt32 {
        swaps[bit] ?? bit
    }

    public mutating func assign(_ source: UInt32, to target: UInt32) {
        guard Self.buttons.contains(where: { $0.bit == source }),
              let other = Self.buttons.first(where: { output(for: $0.bit) == target }),
              other.bit != source else { return }
        swaps[other.bit] = output(for: source)
        swaps[source] = target
    }

    public mutating func resetButtons() { swaps.removeAll() }

    func stick(_ x: Float, _ y: Float) -> (Float, Float) {
        let (u, v) = GamepadCapture.deadZoned(x, y, min(max(deadzone, 0), 0.5))
        let gain = min(max(sensitivity, 0.25), 2)
        guard gain != 1 else { return (u, v) }
        let scale = gain / max(1, hypot(u, v) * gain)
        return (u * scale, v * scale)
    }
}
// End: PadProfile

// MARK: - PadProfiles
// Saves and loads the profiles.
public struct PadProfiles: Codable, Equatable {
    public static let defaultsKey = "controllerProfiles.v1"
    public var profiles: [PadProfile] = []
    public var controllers: [String: UUID] = [:]
    public var games: [String: UUID] = [:]

    public init() {}

    public init(data: Data) {
        self = (try? JSONDecoder().decode(Self.self, from: data)) ?? Self()
    }

    public func resolve(controllerID: String, gameID: String? = nil) -> PadProfile? {
        if let gameID, let profile = profiles.first(where: { $0.id == games[gameID] }) {
            return profile
        }
        return profiles.first { $0.id == controllers[controllerID] }
    }

    public mutating func remove(_ id: UUID) {
        profiles.removeAll { $0.id == id }
        controllers = controllers.filter { $0.value != id }
        games = games.filter { $0.value != id }
    }
}
// End: PadProfiles
