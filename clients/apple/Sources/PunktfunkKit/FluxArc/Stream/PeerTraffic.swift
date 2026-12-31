#if os(macOS)
import Darwin
import Foundation
import os

// MARK: - PeerTraffic
// Counts bytes on the AirDrop and AirPlay interface.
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
// End: PeerTraffic
#endif
