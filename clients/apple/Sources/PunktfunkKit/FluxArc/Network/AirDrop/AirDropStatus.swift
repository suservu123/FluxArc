#if os(macOS)
import PunktfunkShared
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
            text = (String(localized: L10n.appleFluxAdOffPerm),
                    String(localized: L10n.appleFluxAdNotRemoved),
                    .blocked, .retry)
        case _ where radio == .restoring:
            text = (String(localized: L10n.appleFluxAdRestoring), String(localized: L10n.appleFluxMoment), .quiet, nil)
        case _ where radio == .restoreFailed && permissionStays:
            text = (String(localized: L10n.appleFluxAdRestoreFailed),
                    String(localized: L10n.appleFluxAdRestartBoth),
                    .blocked, .retry)
        case _ where radio == .restoreFailed:
            text = (String(localized: L10n.appleFluxAdRestoreFailed), String(localized: L10n.appleFluxAdRestart), .blocked, nil)
        case .off:
            text = (String(localized: L10n.appleFluxAdNeedsPerm), String(localized: L10n.appleFluxAdAllowFirst), .blocked, .allow)
        case .oldHelper:
            text = (String(localized: L10n.appleFluxAdNeedsPerm),
                    String(localized: L10n.appleFluxAdOldHelper), .blocked, .allow)
        case .needsApproval:
            text = (String(localized: L10n.appleFluxAdWaitingApproval),
                    String(localized: L10n.appleFluxAdTurnOn), .blocked, .openSettings)
        case .failed:
            text = (String(localized: L10n.appleFluxAdUnregistered),
                    String(localized: L10n.appleFluxAdUnregisteredNote), .blocked, .retry)
        case .allowed:
            switch radio {
            case .idle: text = (String(localized: L10n.appleFluxAdReady), String(localized: L10n.appleFluxAdReadyNote), .ready, nil)
            case .noHelper: text = (String(localized: L10n.appleFluxAdSilent), String(localized: L10n.appleFluxAdSilentNote), .blocked, nil)
            case .waiting: text = (String(localized: L10n.appleFluxAdAsking), String(localized: L10n.appleFluxAdMayOn), .quiet, nil)
            case .notNeeded: text = (String(localized: L10n.appleFluxAdNotNeeded), String(localized: L10n.appleFluxAdNotWifi), .quiet, nil)
            case .unknownRoute: text = (String(localized: L10n.appleFluxAdUnknownNet), String(localized: L10n.appleFluxAdUnknownNetNote), .blocked, nil)
            case .paused: text = (String(localized: L10n.appleFluxAdPaused), String(localized: L10n.appleFluxAdPausedNote), .active, nil)
            case .alreadyOff: text = (String(localized: L10n.appleFluxAdAlreadyOff), String(localized: L10n.appleFluxAdLeavesOff), .quiet, nil)
            case .noRadio: text = (String(localized: L10n.appleFluxAdNoNeedMac), String(localized: L10n.appleFluxAdNoRadio), .quiet, nil)
            case .pauseFailed: text = (String(localized: L10n.appleFluxAdPauseFailed), String(localized: L10n.appleFluxAdContinues), .blocked, nil)
            case .restoring, .restoreFailed: return nil
            }
        }
        (title, detail, tone, action) = text
    }
}
// End: AirDropStatus
#endif
