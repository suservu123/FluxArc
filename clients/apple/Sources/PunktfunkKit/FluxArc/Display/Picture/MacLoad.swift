#if os(macOS)
import Foundation
import IOKit

// MARK: - MacLoad
// Reads how busy the Mac's GPU is.
public struct MacLoad {
    private var last: (busy: UInt64, total: UInt64)?

    public init() {}

    public mutating func cpu() -> Double? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let status = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard status == KERN_SUCCESS else { return nil }
        let ticks = info.cpu_ticks
        let busy = UInt64(ticks.0) + UInt64(ticks.1) + UInt64(ticks.3)
        let now = (busy: busy, total: busy + UInt64(ticks.2))
        defer { last = now }
        guard let last, now.total > last.total, now.busy >= last.busy else { return nil }
        return min(1, Double(now.busy - last.busy) / Double(now.total - last.total))
    }

    public static func gpu() -> Double? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOAccelerator"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        let stats = IORegistryEntryCreateCFProperty(
            service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any]
        guard let percent = stats?["Device Utilization %"] as? NSNumber else { return nil }
        return min(1, percent.doubleValue / 100)
    }
}
// End: MacLoad
#endif
