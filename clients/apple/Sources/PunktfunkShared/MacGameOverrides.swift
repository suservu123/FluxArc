import Foundation

/// Device-local choices shared by all preset cards for the same host and title.
/// nil inherits the resolved session value. Zero explicitly selects Native or Automatic.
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

    /// Apply after preset and host settings. The caller can suppress host lines while
    /// retaining host refresh when the returned resolution is set.
    @discardableResult
    public static func apply(
        to effective: inout EffectiveSettings, hostID: UUID, gameID: String?,
        defaults: UserDefaults = .standard
    ) -> Self {
        let local = load(hostID: hostID, gameID: gameID, defaults: defaults)
        if let size = local.resolution {
            effective.width = size.width
            effective.height = size.height
            // Ask for the chosen pixels even with a window-following or scaled preset.
            effective.matchWindow = false
            effective.renderScale = 1
            effective.upscaleFactor = 1
        }
        if let rate = local.bitrateKbps { effective.bitrateKbps = rate }
        if let hdr = local.hdrEnabled { effective.hdrEnabled = hdr }
        if let pad = local.gamepadType { effective.gamepadType = pad }
        return local
    }
}
