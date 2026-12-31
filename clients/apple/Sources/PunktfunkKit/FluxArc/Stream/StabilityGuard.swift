#if os(macOS)
import Darwin
import Foundation
import os

// MARK: - StabilityGuard
// Decides when a stuttering stream should step down.
public struct StabilityGuard {
    private var streak = 0
    public init() {}

    public mutating func observe(jitter: Double?, lossPercent: Double, queue: Double?) -> Bool {
        let bad = (jitter ?? 0) >= 12 || lossPercent >= 1 || (queue ?? 0) >= 30
        streak = bad ? min(streak + 1, 2) : 0
        return streak == 2
    }
}
// End: StabilityGuard
#endif
