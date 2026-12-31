import Darwin
import Foundation

// MARK: - Signal handler
// Runs while the app is dying, so it only uses memory set up beforehand and plain system calls. It
// writes the signal and the call stack, then returns: macOS still makes its own crash report.
nonisolated(unsafe) private var crashPath: UnsafeMutablePointer<CChar>?
nonisolated(unsafe) private var crashFrames: UnsafeMutablePointer<UnsafeMutableRawPointer?>?

private func crashHandler(_ signal: Int32) {
    // macOS never resets SIGTRAP or SIGILL by itself; without this they loop here for good.
    Darwin.signal(signal, SIG_DFL)
    guard let crashPath, let crashFrames else { return }
    let file = open(crashPath, O_WRONLY | O_CREAT | O_TRUNC, 0o600)
    guard file >= 0 else { return }
    let name: StaticString =
        switch signal {
        case SIGSEGV: "SIGSEGV (bad memory access)\n"
        case SIGBUS: "SIGBUS (bad memory access)\n"
        case SIGTRAP: "SIGTRAP (Swift runtime stop)\n"
        case SIGILL: "SIGILL (illegal instruction)\n"
        case SIGFPE: "SIGFPE (arithmetic error)\n"
        default: "SIGABRT (abort or Rust panic)\n"
        }
    _ = write(file, name.utf8Start, name.utf8CodeUnitCount)
    backtrace_symbols_fd(crashFrames, backtrace(crashFrames, 64), file)
    close(file)
}
// End: Signal handler

// MARK: - CrashTrap
// Installs the handler and, on the next launch, reads what it left. Used by FaultLog.swift.
enum CrashTrap {
    static func install(writingTo url: URL) {
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        crashPath = strdup(url.path)
        crashFrames = .allocate(capacity: 64)
        var spare = stack_t()
        spare.ss_sp = .allocate(byteCount: Int(SIGSTKSZ), alignment: 16)
        spare.ss_size = Int(SIGSTKSZ)
        sigaltstack(&spare, nil)
        for number in [SIGSEGV, SIGBUS, SIGTRAP, SIGILL, SIGFPE, SIGABRT] {
            var action = sigaction()
            action.__sigaction_u.__sa_handler = crashHandler
            action.sa_flags = SA_ONSTACK
            sigaction(number, &action, nil)
        }
    }
    // End: CrashTrap

    // MARK: - Reading
    // Turns the raw stack into readable names. "function" is the first frame of the app itself.
    static func read(_ text: String, app: String) -> (signal: String, function: String, stack: [String]) {
        var lines = text.split(separator: "\n").map(String.init)
        let signal = lines.isEmpty ? "unknown signal" : lines.removeFirst()
        var function = "not in the app's own code"
        var found = false
        let stack = lines.prefix(20).map { line -> String in
            let parts = line.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
            guard parts.count > 3 else { return line }
            let name = demangle(parts[3])
            if !found, parts[1] == app, !name.contains("crashHandler") {
                found = true
                function = name
            }
            return "\(parts[1])  \(name)"
        }
        return (signal, function, stack)
    }

    private static func demangle(_ symbol: String) -> String {
        typealias Demangle = @convention(c) (
            UnsafePointer<CChar>, Int, UnsafeMutablePointer<CChar>?, UnsafeMutablePointer<Int>?, UInt32
        ) -> UnsafeMutablePointer<CChar>?
        guard let address = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "swift_demangle"),
            let out = unsafeBitCast(address, to: Demangle.self)(symbol, symbol.utf8.count, nil, nil, 0)
        else { return symbol }
        defer { free(out) }
        return String(cString: out)
    }
}
// End: Reading
