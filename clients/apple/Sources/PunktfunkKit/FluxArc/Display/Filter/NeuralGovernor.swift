#if os(macOS)
import Foundation
import PunktfunkShared

// MARK: - NeuralPlan
// How much work the filter may do now. Links: NeuralEngine.swift.
public struct NeuralPlan: Equatable, Sendable {
    public var network: NeuralNetwork
    public var height: Int
    public init(network: NeuralNetwork, height: Int) {
        self.network = network
        self.height = height
    }
    public var width: Int { height * 16 / 9 }
}
// End: NeuralPlan

// MARK: - NeuralGovernor
// Reduces filter work before frames get late. Links: NeuralSettings.swift.
struct NeuralGovernor: Sendable {
    static let heights = [360, 432, 540, 720]

    let mode: NeuralMode
    let adaptive: Bool
    let period: Double
    private(set) var plan: NeuralPlan
    private(set) var rest = 0.1
    private(set) var isPaused = false
    private var slow = 0.0
    private var calm = 0
    private var nextStart = 0.0
    private var stepAllowed = 0.0
    private let ceiling: Int

    init(mode: NeuralMode, adaptive: Bool, hz: Double, plan fixed: NeuralPlan? = nil) {
        self.mode = mode
        self.adaptive = adaptive
        period = 1 / max(hz, 30)
        switch mode {
        case .off, .performance: plan = NeuralPlan(network: .small, height: 432)
        case .balanced, .auto: plan = NeuralPlan(network: .ht, height: 432)
        case .quality: plan = NeuralPlan(network: .ht, height: 540)
        }
        if let fixed { plan = fixed }
        ceiling = plan.height
    }

    func isResting(at now: Double) -> Bool { isPaused && now < stepAllowed }

    func mayStart(at now: Double) -> Bool { !isPaused && now >= nextStart }

    mutating func finished(inference seconds: Double, at now: Double) {
        nextStart = now + seconds * rest
    }

    mutating func composed(in seconds: Double, at now: Double, thermal: ProcessInfo.ThermalState = .nominal) {
        guard adaptive else { return }
        let budget = max(period * 0.7, 0.008)
        slow += ((seconds > budget ? 1 : 0) - slow) * 0.05
        if slow > 0.12 {
            calm = 0
            rest = min(rest * 1.06 + 0.01, 6)
        } else if slow < 0.03 {
            calm += 1
            rest = max(rest * 0.99, 0.05)
        }
        guard now >= stepAllowed else { return }
        if thermal == .critical || (rest >= 6 && plan.height == Self.heights[0] && slow > 0.3) {
            isPaused = true
            stepAllowed = now + 10
        } else if isPaused {
            isPaused = false
            rest = 3
            stepAllowed = now + 5
        } else if (rest > 2.5 || thermal == .serious), let lower = Self.heights.last(where: { $0 < plan.height }) {
            plan.height = lower
            rest = 1
            stepAllowed = now + 3
        } else if rest <= 0.1, calm > Int(8 / period), thermal == .nominal,
                  let higher = Self.heights.first(where: { $0 > plan.height }), higher <= ceiling {
            plan.height = higher
            calm = 0
            stepAllowed = now + 8
        }
    }
}
// End: NeuralGovernor
#endif
