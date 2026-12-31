import Foundation

// MARK: - NetworkPolicy
// Settings chosen by the kind of network. Links: EffectiveSettings.swift.
public enum NetworkPolicy: String, CaseIterable, Sendable {
    case inherited = "Use bitrate setting"
    case remote = "Tailscale only"
    case adaptive = "All connections"

    public func apply(to settings: inout EffectiveSettings, tailnet: Bool) {
        if self == .adaptive || (self == .remote && tailnet) { settings.bitrateKbps = 0 }
    }
}

public extension EffectiveSettings {
    mutating func prioritizeInput() {
        competitive = true
        bitrateKbps = 0
        presentPriority = "latency"
        smoothBuffer = 0
        vsync = false
        allowVRR = true
        hdrEnabled = false
        tenBitSdr = false
        enable444 = false
        upscaleFactor = 1
        upscaleQuality = .off
    }
}
// End: NetworkPolicy
