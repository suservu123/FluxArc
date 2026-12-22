#if os(macOS)
import Darwin
import Foundation
import os

/// One sample per second. A lone blip should not slow the next climb.
public struct StabilityGuard {
    private var streak = 0
    public init() {}

    public mutating func observe(jitter: Double?, lossPercent: Double, queue: Double?) -> Bool {
        let bad = (jitter ?? 0) >= 12 || lossPercent >= 1 || (queue ?? 0) >= 30
        streak = bad ? min(streak + 1, 2) : 0
        return streak == 2
    }
}

/// Passive local interface counters only. No packet capture or interface changes.
public enum PeerTraffic {
    public static func awdlBytes() -> UInt64? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let list else { return nil }
        defer { freeifaddrs(list) }
        var cursor: UnsafeMutablePointer<ifaddrs>? = list
        while let entry = cursor?.pointee {
            cursor = entry.ifa_next
            guard entry.ifa_addr?.pointee.sa_family == UInt8(AF_LINK),
                  String(cString: entry.ifa_name) == "awdl0",
                  let data = entry.ifa_data?.assumingMemoryBound(to: if_data.self) else { continue }
            return UInt64(data.pointee.ifi_ibytes) + UInt64(data.pointee.ifi_obytes)
        }
        return nil
    }
}
#endif
