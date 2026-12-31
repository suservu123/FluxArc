// MARK: - PadTestLayout
// Sizes of the test page for the window size. Links: PadPartModel.swift, PunktfunkConnection.swift.
public enum PadTestLayout: String, CaseIterable, Identifiable, Sendable {
    case auto = "Auto", dualSense = "DualSense", edge = "DualSense Edge", dualShock4 = "DualShock 4"
    case xbox = "Xbox Wireless", elite2 = "Xbox Elite 2", switchPro = "Switch Pro"
    case steam = "Steam Controller (2015)", steam2025 = "Steam Controller (2025)"
    case eightBitDo = "8BitDo", gameCube = "GameCube"

    public var id: String { rawValue }
    public func isModel(real: Bool) -> Bool { self == .auto ? real : self == .dualSense || self == .edge }
    public func isEdge(real: Bool) -> Bool { self == .auto ? real : self == .edge }
    public func hasDualSenseFeatures(real: Bool) -> Bool { real && isModel(real: true) }
    #if os(macOS)
    public func partModel(kind: PunktfunkConnection.GamepadType?, name: String) -> PadPartModel? {
        switch self {
        case .auto: Self.matching(kind: kind, name: name.lowercased())?.partModel(kind: nil, name: "")
        case .dualSense, .edge: nil
        case .dualShock4: .dualShock4
        case .xbox: .xbox
        case .elite2: .elite2
        case .switchPro: .switchPro
        case .steam: .steam2015
        case .steam2025: .steam2025
        case .eightBitDo: .eightBitDo
        case .gameCube: .gameCube
        }
    }

    private static func matching(kind: PunktfunkConnection.GamepadType?, name: String) -> PadTestLayout? {
        if name.contains("8bitdo") { return .eightBitDo }
        if name.contains("gamecube") { return .gameCube }
        switch kind {
        case .dualShock4: return .dualShock4
        case .xboxOne: return name.contains("elite") ? .elite2 : .xbox
        case .switchPro: return .switchPro
        case .steamController: return .steam2025
        default: return nil
        }
    }
    #endif
}
// End: PadTestLayout
