import Foundation

// MARK: - MacGameOverrides
// Per-game choices: save, load and apply. Links: UpscaleQuality.swift, EffectiveSettings.swift,
// DeepLink.swift.
public struct MacGameOverrides: Codable, Equatable, Sendable {
    public struct Resolution: Codable, Hashable, Sendable {
        public let width: Int
        public let height: Int

        public init(width: Int, height: Int) {
            self.width = width
            self.height = height
        }
    }

    public var resolution: Resolution?
    public var bitrateKbps: Int?
    public var hdrEnabled: Bool?
    public var gamepadType: Int?
    public var refreshHz: Int?
    public var codec: String?
    public var upscale: String?
    public var upscaler: String?
    public var sharpness: Double?
    public var allowVRR: Bool?
    public var audioChannels: Int?
    public var enable444: Bool?
    public var rumbleStrength: Double?
    public var triggerStrength: Double?
    public var competitive: Bool?

    public init() {}

    private static func key(hostID: UUID, gameID: String) -> String {
        "punktfunk.macGame.\(hostID.uuidString).\(Data(gameID.utf8).base64EncodedString())"
    }

    public static func load(
        hostID: UUID, gameID: String?, defaults: UserDefaults = .standard
    ) -> Self {
        guard let gameID, !gameID.isEmpty, gameID != DeepLink.desktopID,
              let data = defaults.data(forKey: key(hostID: hostID, gameID: gameID)),
              let value = try? JSONDecoder().decode(Self.self, from: data)
        else { return Self() }
        return value
    }

    public func save(hostID: UUID, gameID: String, defaults: UserDefaults = .standard) {
        guard !gameID.isEmpty, gameID != DeepLink.desktopID else { return }
        let key = Self.key(hostID: hostID, gameID: gameID)
        if self == Self() {
            defaults.removeObject(forKey: key)
        } else if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: key)
        }
    }

    @discardableResult
    public static func apply(
        to effective: inout EffectiveSettings, hostID: UUID, gameID: String?,
        defaults: UserDefaults = .standard
    ) -> Self {
        let local = load(hostID: hostID, gameID: gameID, defaults: defaults)
        local.apply(to: &effective)
        return local
    }

    public func applyLive(to effective: inout EffectiveSettings) {
        if let inherited = effective.inheritedLive { effective.live = inherited }
        if let upscaler = upscaler.flatMap(Upscaler.init) { effective.upscaler = upscaler }
        if let sharpness { effective.sharpness = min(max(sharpness, 0), 1) }
        if let allowVRR { effective.allowVRR = allowVRR }
        if let strength = rumbleStrength { effective.rumbleStrength = strength }
        if let strength = triggerStrength { effective.triggerStrength = strength }
        if effective.competitive { effective.allowVRR = true }
    }

    public func apply(to effective: inout EffectiveSettings) {
        if let size = resolution {
            effective.width = size.width
            effective.height = size.height
            effective.matchWindow = false
            effective.renderScale = 1
            effective.upscaleFactor = 1
        }
        if let quality = upscale.flatMap(UpscaleQuality.init) {
            effective.upscaleQuality = quality
            effective.upscaleFactor = quality.factor
        }
        if let hz = refreshHz { effective.refreshHz = hz }
        if let codec = codec { effective.codec = codec }
        if let channels = audioChannels { effective.audioChannels = channels }
        if let full = enable444 { effective.enable444 = full }
        if let rate = bitrateKbps { effective.bitrateKbps = rate }
        if let hdr = hdrEnabled { effective.hdrEnabled = hdr }
        if let pad = gamepadType { effective.gamepadType = pad }
        applyLive(to: &effective)
    }

    private static func key(display: String) -> String { "punktfunk.display.\(display)" }

    public static func load(display: String?, defaults: UserDefaults = .standard) -> Self {
        guard let display, let data = defaults.data(forKey: key(display: display)),
              let value = try? JSONDecoder().decode(Self.self, from: data)
        else { return Self() }
        return value
    }

    public func save(display: String, defaults: UserDefaults = .standard) {
        if self == Self() {
            defaults.removeObject(forKey: Self.key(display: display))
        } else if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.key(display: display))
        }
    }
}
// End: MacGameOverrides
