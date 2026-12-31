#if os(macOS)
import AppKit
import Network

// MARK: - InstantResumeWait
// Waits for the network to return before reconnecting.
@MainActor
public final class InstantResumeWait {
    private let monitor = NWPathMonitor()
    private let center = NSWorkspace.shared.notificationCenter
    private var observer: NSObjectProtocol?
    private var timer: Task<Void, Never>?
    private var offline = false
    private var completion: (@MainActor (Bool) -> Void)?

    public init(completion: @escaping @MainActor (_ timedOut: Bool) -> Void) {
        self.completion = completion
    }

    public func start(after delay: Duration) {
        guard completion != nil, timer == nil else { return }
        observer = center.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.ready() }
        }
        monitor.pathUpdateHandler = { [weak self] path in
            let available = path.status != .unsatisfied
            Task { @MainActor in self?.pathChanged(available: available) }
        }
        monitor.start(queue: .main)
        timer = Task { [weak self] in
            do {
                try await Task.sleep(for: delay)
                self?.ready()
                try await Task.sleep(for: .seconds(120))
                self?.finish(timedOut: true)
            } catch { return }
        }
    }

    func pathChanged(available: Bool) {
        let recovered = offline && available
        offline = !available
        if recovered { ready() }
    }

    func ready() {
        if !offline { finish(timedOut: false) }
    }

    func finish(timedOut: Bool) {
        guard let completion else { return }
        cancel()
        completion(timedOut)
    }

    public func cancel() {
        completion = nil
        timer?.cancel()
        monitor.cancel()
        if let observer { center.removeObserver(observer) }
        observer = nil
    }

    deinit {
        timer?.cancel()
        monitor.cancel()
        if let observer { center.removeObserver(observer) }
    }
}
// End: InstantResumeWait
#endif
