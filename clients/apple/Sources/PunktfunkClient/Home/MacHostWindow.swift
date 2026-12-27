// The Mac's host page (`HostPanel`) drops over the main window. Streaming, browsing, waking and
// pairing belong to that window, so the page hands those over and closes.

#if os(macOS)
import PunktfunkKit
import SwiftUI

/// Carries one request from a host page to a main window. The first main window to `take` it
/// acts on it; `mainWindows` says whether one is open to take it at all.
@MainActor
final class MacHostRouter: ObservableObject {
    static let shared = MacHostRouter()
    @Published private(set) var pending: HostPageRequest?
    var mainWindows = 0
    /// A busy window is opening a window for `pending`.
    private var opening = false

    func send(_ request: HostPageRequest) { pending = request }

    func take() -> HostPageRequest? {
        defer {
            pending = nil
            opening = false
        }
        return pending
    }

    /// Whether a busy window should open a window for `request`: nobody took it and no window
    /// is opening for it yet.
    func claimOpening(_ request: HostPageRequest) -> Bool {
        guard pending == request, !opening else { return false }
        opening = true
        return true
    }
}
#endif
