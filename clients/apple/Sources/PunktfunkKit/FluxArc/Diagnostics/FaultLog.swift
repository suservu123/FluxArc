import Foundation

// MARK: - Areas
// The parts of the app the report lists, and which log categories belong to each. A category not
// listed here counts as "App". Rust core categories start with "core".
enum FaultArea: String, CaseIterable {
    case display = "Display"
    case sound = "Sound"
    case network = "Network"
    case controller = "Controller"
    case input = "Keyboard and mouse"
    case filter = "FluxArc Filter"
    case vr = "VR"
    case app = "App"
    case crash = "Crash"

    init(category: String) {
        switch category {
        case "display", "present", "presenter", "video", "pyrowave", "screens", "stats": self = .display
        case "audio": self = .sound
        case "session", "pump", "airdrop", "pairing-store", "core": self = .network
        case "gamepad", "pad-audio", "pad-bluetooth": self = .controller
        case "input": self = .input
        case "neural": self = .filter
        case "vr": self = .vr
        default: self = category.hasPrefix("core.") ? .network : .app
        }
    }
}
// End: Areas

// MARK: - FaultLog
// Writes a text report: each area "OK" or its number of errors, then where the errors are. The file is
// only touched when its text would change, to spare the disk. OK means no error was logged since the
// app opened; "Crash" is about the run before. Fed by ClientLog.swift and CrashTrap.swift; opened from
// Help, see FaultLogCommands.swift.
public final class FaultLog: @unchecked Sendable {
    public static let shared = FaultLog(
        url: FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Logs/FluxArc-report.txt"),
        enabled: NSClassFromString("XCTestCase") == nil)

    private struct Fault {
        let area: FaultArea
        let place, function, message, time: String
        var count = 1
        var written: Date
    }

    public let url: URL
    private let enabled: Bool
    private let repeatAfter: TimeInterval
    private let queue = DispatchQueue(label: "fluxarc.faultlog", qos: .utility)
    private var faults: [Fault] = []
    private var total: [FaultArea: Int] = [:]

    init(url: URL, enabled: Bool = true, repeatAfter: TimeInterval = 60) {
        self.url = url
        self.enabled = enabled
        self.repeatAfter = repeatAfter
    }
    // End: FaultLog

    // MARK: - Recording
    // start() writes the all-OK report at launch. An error rewrites it; a repeat from the same place
    // only once a minute, so an error loop can't hammer the disk.
    public func start() {
        guard enabled else { return }
        CrashTrap.install(writingTo: crashURL)
        queue.async { [self] in
            takeCrash()
            save()
        }
    }

    var crashURL: URL { url.deletingLastPathComponent().appendingPathComponent("FluxArc-crash.txt") }

    // Moves what CrashTrap left behind into the report.
    private func takeCrash() {
        guard let text = try? String(contentsOf: crashURL, encoding: .utf8) else { return }
        let app = Bundle.main.executableURL?.lastPathComponent ?? "Punktfunk"
        let crash = CrashTrap.read(text, app: app)
        let date =
            (try? FileManager.default.attributesOfItem(atPath: crashURL.path)[.modificationDate] as? Date) ?? Date()
        total[.crash, default: 0] += 1
        faults.append(Fault(
            area: .crash, place: "not recorded, see the function and stack", function: crash.function,
            message: "\(crash.signal) in the last run\n" + crash.stack.map { "    \($0)" }.joined(separator: "\n"),
            time: date.formatted(date: .numeric, time: .standard), written: date))
        try? FileManager.default.removeItem(at: crashURL)
    }

    func record(
        area category: String, message: String, file: String, function: String, line: Int,
        at date: Date = Date()
    ) {
        guard enabled else { return }
        queue.async { [self] in
            let area = FaultArea(category: category), place = "\(file):\(line)"
            total[area, default: 0] += 1
            if let i = faults.firstIndex(where: { $0.place == place }) {
                faults[i].count += 1
                guard date.timeIntervalSince(faults[i].written) >= repeatAfter else { return }
                faults[i].written = date
            } else if faults.count < 50 {
                let time = date.formatted(date: .numeric, time: .standard)
                faults.append(Fault(
                    area: area, place: place, function: function, message: message, time: time, written: date))
            } else {
                return
            }
            save()
        }
    }

    func flush() { queue.sync {} }
    // End: Recording

    // MARK: - Report
    // The report of the last run with errors is kept as FluxArc-report.old.txt.
    var report: String {
        let count = total.values.reduce(0, +)
        var text = "FluxArc report: " + (count == 0 ? "all OK" : "\(count) error\(count == 1 ? "" : "s")") + "\n\n"
        for area in FaultArea.allCases {
            let n = total[area] ?? 0
            text += "\(area.rawValue): \(n == 0 ? "OK" : "\(n) error\(n == 1 ? "" : "s")")\n"
        }
        guard !faults.isEmpty else { return text }
        let info = Bundle.main.infoDictionary
        let build = info?["FluxArcBuild"] ?? info?["CFBundleVersion"] ?? "?"
        text += "\nWhere (FluxArc build \(build), macOS \(ProcessInfo.processInfo.operatingSystemVersionString)):\n"
        for fault in faults {
            text += """

                [\(fault.time)] \(fault.area.rawValue), \(fault.count) time\(fault.count == 1 ? "" : "s")
                File:     \(fault.place)
                Function: \(fault.function)
                Error:    \(fault.message)

                """
        }
        return text
    }

    private func save() {
        let files = FileManager.default, text = report
        let before = try? String(contentsOf: url, encoding: .utf8)
        guard text != before else { return }
        if faults.isEmpty, before != nil {
            let old = url.deletingPathExtension().appendingPathExtension("old.txt")
            try? files.removeItem(at: old)
            try? files.moveItem(at: url, to: old)
        }
        try? files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(text.utf8).write(to: url, options: .atomic)
    }
}
// End: Report
