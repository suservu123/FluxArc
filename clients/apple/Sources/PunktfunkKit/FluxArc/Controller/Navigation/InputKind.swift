import CoreGraphics
import Observation

// MARK: - LastInput
// Remembers which device was used last.
public struct LastInput {
    public private(set) var isPad = false
    private var rest = CGPoint.zero

    public init() {}

    public mutating func pad(mouse: CGPoint) { (isPad, rest) = (true, mouse) }

    public mutating func mouse(_ point: CGPoint, clicked: Bool) {
        if isPad, clicked || hypot(point.x - rest.x, point.y - rest.y) > 24 { isPad = false }
    }

    public mutating func unplugged() { isPad = false }
}
// End: LastInput

#if os(macOS)

// MARK: - InputKind
// Kind of input device, used to pick on-screen hints.
@MainActor
@Observable
public final class InputKind {
    public static let shared = InputKind()
    public private(set) var isPad = false
    @ObservationIgnored private var last = LastInput()

    func update(_ change: (inout LastInput) -> Void) {
        change(&last)
        if isPad != last.isPad { isPad = last.isPad }
    }
}
// End: InputKind
#endif
