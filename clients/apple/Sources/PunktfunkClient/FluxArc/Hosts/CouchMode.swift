#if os(macOS)
import AppKit
import GameController
import PunktfunkKit
import SwiftUI

// MARK: - CouchMode
// Couch mode switch for playing from the sofa. Links: PadPointer.swift, PadStops.swift.
enum CouchMode {
    static let key = "fluxarc.couch"
}

struct CouchSwitch: View {
    @AppStorage(CouchMode.key) private var couch = false
    private static var entered = false

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .onReceive(NotificationCenter.default.publisher(for: .GCControllerDidConnect)) { _ in enter() }
            .onReceive(NotificationCenter.default.publisher(for: .GCControllerDidDisconnect)) { _ in leave() }
            .onAppear { if GCController.controllers().isEmpty { couch = false } else { enter() } }
    }

    private func enter() {
        guard PadPointer.shared.isAllowed() else { return }
        couch = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            if couch, let window = Self.window, !window.styleMask.contains(.fullScreen) {
                window.toggleFullScreen(nil)
                Self.entered = true
                try? await Task.sleep(for: .seconds(1))
            }
            if couch { PadStops.first() }
        }
    }

    private static var window: NSWindow? {
        NSApp.mainWindow ?? NSApp.keyWindow ?? NSApp.windows.first { $0.isVisible && $0.canBecomeMain }
    }

    private func leave() {
        guard GCController.controllers().isEmpty else { return }
        couch = false
        PadStops.clear()
        if Self.entered, PadPointer.shared.isAllowed(), let window = Self.window,
           window.styleMask.contains(.fullScreen) {
            window.toggleFullScreen(nil)
        }
        Self.entered = false
    }
}
// End: CouchMode
#endif
