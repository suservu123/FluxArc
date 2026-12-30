#if os(macOS)
import Foundation

public struct AirDropStatus: Equatable, Sendable {
    public enum Tone: Sendable { case blocked, quiet, ready, active }
    public enum Action: Sendable { case allow, retry, openSettings }

    public let title: String
    public let detail: String
    public let tone: Tone
    public let action: Action?

    public init?(wanted: Bool, permission: AirRadio.Permission, radio: AirRadioChannel.State) {
        guard wanted else { return nil }
        let text: (String, String, Tone, Action?)
        switch permission {
        case .off:
            text = ("Not active · Needs permission", "AirDrop stays on until you allow FluxArc to pause it.", .blocked, .allow)
        case .oldHelper:
            text = ("Not active · Needs permission",
                    "An older AirDrop helper is still installed. Allow the new one and it removes the old one.", .blocked, .allow)
        case .needsApproval:
            text = ("Not active · Waiting for your approval",
                    "Turn on FluxArc under Allow in the Background. macOS asks for this once.", .blocked, .openSettings)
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
            case .restoring: text = ("Turning AirDrop back on", "This takes a moment.", .quiet, nil)
            case .pauseFailed: text = ("Couldn't pause AirDrop", "Your stream continues with it on.", .blocked, nil)
            case .restoreFailed: text = ("Couldn't turn AirDrop back on", "Restart your Mac to bring it back.", .blocked, nil)
            }
        }
        (title, detail, tone, action) = text
    }
}
#endif
