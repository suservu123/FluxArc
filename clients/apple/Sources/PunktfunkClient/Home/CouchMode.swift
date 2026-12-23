// A controller plugged in while no stream runs turns the app into its couch self: the window
// fills the screen and bigger cards. Unplugging the last one puts it back.

#if os(macOS)
import AppKit
import GameController
import PunktfunkKit
import SwiftUI

enum CouchMode {
    static let key = "fluxarc.couch"
}

struct CouchSwitch: View {
    @AppStorage(CouchMode.key) private var couch = false
    /// The window's size before it grew, to give back.
    @State private var smallFrame: NSRect?
    @Environment(\.accessibilityReduceMotion) private var reduced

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
        if let window = NSApp.mainWindow ?? NSApp.keyWindow, !window.styleMask.contains(.fullScreen),
           let screen = window.screen {
            if smallFrame == nil { smallFrame = window.frame }
            grow(window, to: screen.visibleFrame)
        }
        Task { @MainActor in
            // After the bigger cards have been laid out.
            try? await Task.sleep(for: .milliseconds(350))
            if couch { PadStops.first() }
        }
    }

    private func grow(_ window: NSWindow, to frame: NSRect) {
        WindowMorph.resize(window, to: frame, animated: !reduced)
    }

    private func leave() {
        guard GCController.controllers().isEmpty else { return }
        couch = false
        PadStops.clear()
        if let smallFrame, PadPointer.shared.isAllowed(), let window = NSApp.mainWindow ?? NSApp.keyWindow {
            grow(window, to: smallFrame)
        }
        smallFrame = nil
    }
}
#endif
