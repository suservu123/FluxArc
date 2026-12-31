#if os(macOS)
import AppKit
import PunktfunkKit
import SwiftUI

// MARK: - FaultLogCommands
// Help menu item that shows the report in Finder. Links: FaultLog.swift.
struct FaultLogCommands: Commands {
    var body: some Commands {
        CommandGroup(after: .help) {
            Button("Show Error Report") {
                NSWorkspace.shared.activateFileViewerSelecting([FaultLog.shared.url])
            }
        }
    }
}
// End: FaultLogCommands
#endif
