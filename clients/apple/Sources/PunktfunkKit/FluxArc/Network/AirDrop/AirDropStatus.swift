#if os(macOS)
import Foundation

// MARK: - AirDropStatus
// Text and colour of the AirDrop status line in Settings. Links: AirRadio.swift, AirRadioChannel.swift.
public struct AirDropStatus: Equatable, Sendable {
    public enum Tone: Sendable { case blocked, quiet, ready, active }
    public enum Action: Sendable { case allow, retry, openSettings }

    public let title: String
    public let detail: String
    public let tone: Tone
    public let action: Action?

    public init?(wanted: Bool, permission: AirRadio.Permission, radio: AirRadioChannel.State) {
        let text: (String, String, Tone, Action?)
        let permissionStays = !wanted && (permission == .allowed || permission == .needsApproval)
        switch permission {
        case _ where !wanted && radio != .restoring && radio != .restoreFailed:
            guard permissionStays else { return nil }
            text = ("Off · Permission is still there",
                    "FluxArc no longer pauses AirDrop, but macOS didn't remove the permission. Try again, or turn off FluxArc in Login Items & Extensions.",
                    .blocked, .retry)
        case _ where radio == .restoring:
            text = ("Turning AirDrop back on", "This takes a moment.", .quiet, nil)
        case _ where radio == .restoreFailed && permissionStays:
            text = ("Couldn't turn AirDrop back on",
                    "Restart your Mac to bring it back. macOS also didn't remove the permission: try again, or turn off FluxArc in Login Items & Extensions.",
                    .blocked, .retry)
        case _ where radio == .restoreFailed:
            text = ("Couldn't turn AirDrop back on", "Restart your Mac to bring it back.", .blocked, nil)
        case .off:
            text = ("Not active · Needs permission", "AirDrop stays on until you allow FluxArc to pause it.", .blocked, .allow)
        case .oldHelper:
            text = ("Not active · Needs permission",
                    "An older AirDrop helper is still installed. Allow the new one and it removes the old one.", .blocked, .allow)
        case .needsApproval:
            text = ("Not active · Waiting for your approval",
                    "In Login Items & Extensions, scroll to the list of background apps, then turn on FluxArc.", .blocked, .openSettings)
        case .failed:
            text = ("Not active · macOS didn't register the helper",
                    "AirDrop stays on. If trying again doesn't help, restart your Mac.", .blocked, .retry)
        case .allowed:
            switch radio {
            case .idle: text = ("Ready", "AirDrop, Handoff and iPhone syncing pause during a stream over Wi-Fi, then come back.", .ready, nil)
            case .noHelper: text = ("Not active · The helper isn't answering", "AirDrop stays on. Restart your Mac, or turn this off and on again.", .blocked, nil)
            case .waiting: text = ("Asking macOS to pause AirDrop", "It may still be on.", .quiet, nil)
            case .notNeeded: text = ("Not needed for this stream", "It doesn't use Wi-Fi, so AirDrop stays on.", .quiet, nil)
            case .unknownRoute: text = ("Not active · Network unknown", "FluxArc can't tell which network this stream uses, so AirDrop stays on.", .blocked, nil)
            case .paused: text = ("Paused now", "AirDrop, Handoff and iPhone syncing come back when the stream ends.", .active, nil)
            case .alreadyOff: text = ("AirDrop was already off", "FluxArc leaves it off after the stream.", .quiet, nil)
            case .noRadio: text = ("Not needed on this Mac", "This Mac has no AirDrop radio to pause.", .quiet, nil)
            case .pauseFailed: text = ("Couldn't pause AirDrop", "Your stream continues with it on.", .blocked, nil)
            case .restoring, .restoreFailed: return nil
            }
        }
        (title, detail, tone, action) = text
    }
}
// End: AirDropStatus
#endif
