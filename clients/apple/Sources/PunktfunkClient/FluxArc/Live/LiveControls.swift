#if os(macOS)
import PunktfunkShared
import AVFoundation
import PunktfunkKit
import Security
import SwiftUI

// MARK: - LiveStatus
// Broadcast status. Links: LiveBroadcaster.swift, PunktfunkConnection.swift.
@MainActor
final class LiveStatus: ObservableObject {
    static let shared = LiveStatus()
    @Published private(set) var state = LiveBroadcaster.State.off
    @Published private(set) var platforms: [String: String] = [:]

    private init() {
        LiveBroadcaster.shared.onState = { state in
            MainActor.assumeIsolated {
                if state == .connecting { LiveStatus.shared.platforms = [:] }
                LiveStatus.shared.state = state
            }
        }
        LiveBroadcaster.shared.onDestination = { name, problem in
            MainActor.assumeIsolated { LiveStatus.shared.platforms[name] = problem ?? String(localized: L10n.appleFluxLive) }
        }
    }

    var isOn: Bool { state == .live || state == .connecting }

    static let micKey = "fluxarc.liveMic"
    static let micCleanKey = "fluxarc.liveMicClean"
    static let micVolumeKey = "fluxarc.liveMicVolume"
    static let gameVolumeKey = "fluxarc.liveGameVolume"

    static func applyAudio() {
        let d = UserDefaults.standard
        let (on, clean) = (d.bool(forKey: micKey), d.object(forKey: micCleanKey) as? Bool ?? true)
        let volume = Float(d.object(forKey: micVolumeKey) as? Double ?? 1)
        let game = Float(d.object(forKey: gameVolumeKey) as? Double ?? 1)
        guard on else { return LiveBroadcaster.shared.setMic(on: false, clean: clean, volume: volume, game: game) }
        AVCaptureDevice.requestAccess(for: .audio) { granted in
            LiveBroadcaster.shared.setMic(on: granted, clean: clean, volume: volume, game: game)
        }
    }

    func toggle(_ connection: PunktfunkConnection?) {
        Self.applyAudio()
        guard let connection else { return }
        if isOn { return LiveBroadcaster.shared.stop() }
        LiveBroadcaster.shared.start(Self.settings(), from: connection)
    }

    func toggleActive() {
        Self.applyAudio()
        if isOn { return LiveBroadcaster.shared.stop() }
        LiveBroadcaster.shared.startFromActive(Self.settings())
    }

    static let hevcKey = "fluxarc.liveHEVC"

    private static func settings() -> LiveBroadcaster.Settings {
        let defaults = UserDefaults.standard
        let quality = LiveQuality(rawValue: defaults.string(forKey: LiveQuality.key) ?? "") ?? .p1080
        let frame = LiveFrame.current.canvas(quality.height)
        let kbps = min(max(quality.kbps * frame.width * frame.height / (quality.height * quality.height * 16 / 9), 1000), 20_000)
        return .init(
            destinations: LivePlatform.allCases.filter(\.isOn).map {
                .init(name: $0.title, server: $0.server, key: LiveKey.load($0.keyAccount))
            },
            height: quality.height, fps: quality.fps, videoKbps: kbps,
            hevc: defaults.bool(forKey: hevcKey), canvas: frame)
    }
}
// End: LiveStatus

// MARK: - LiveQuality
// Broadcast quality choices.
enum LiveQuality: String, CaseIterable, Identifiable {
    case p720, p1080at30, p1080at45, p1080
    static let key = "fluxarc.liveQuality"
    var id: Self { self }
    var height: Int { self == .p720 ? 720 : 1080 }
    var fps: Int { self == .p1080at30 ? 30 : self == .p1080at45 ? 45 : 60 }
    var kbps: Int { self == .p1080 ? 6000 : self == .p1080at45 ? 5500 : 4500 }
    var title: String { "\(height)p\(fps) · \(Double(kbps) / 1000) Mbit/s" }
}
// End: LiveQuality

// MARK: - LiveFrame
// Layout of camera and game in the picture. Links: LiveBroadcaster.swift.
enum LiveFrame: String, CaseIterable, Identifiable {
    case wide, tall, square, feed, classic, ultrawide, custom
    static let key = "fluxarc.liveFrame"
    static let widthKey = "fluxarc.liveFrameWidth"
    static let heightKey = "fluxarc.liveFrameHeight"
    var id: Self { self }
    private var ratio: (Int, Int) {
        switch self {
        case .wide, .custom: (16, 9)
        case .tall: (9, 16)
        case .square: (1, 1)
        case .feed: (4, 5)
        case .classic: (4, 3)
        case .ultrawide: (21, 9)
        }
    }
    var title: String {
        switch self {
        case .wide: "16:9 landscape"
        case .tall: "9:16 portrait"
        case .square: "1:1 square"
        case .feed: "4:5"
        case .classic: "4:3"
        case .ultrawide: "21:9"
        case .custom: String(localized: L10n.appleFluxCustom)
        }
    }
    static var current: LiveFrame {
        LiveFrame(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .wide
    }
    func canvas(_ shortSide: Int) -> LiveBroadcaster.Canvas {
        guard self == .custom else { return .init(ratio: ratio, shortSide: shortSide) }
        let defaults = UserDefaults.standard
        let (w, h) = (defaults.integer(forKey: Self.widthKey), defaults.integer(forKey: Self.heightKey))
        return .init(width: w > 0 ? w : 1920, height: h > 0 ? h : 1080)
    }
}
// End: LiveFrame

// MARK: - LivePlatform
// Streaming services.
enum LivePlatform: String, CaseIterable, Identifiable {
    case twitch, youtube, facebook, custom
    var id: Self { self }
    var title: String {
        switch self {
        case .twitch: "Twitch"
        case .youtube: "YouTube"
        case .facebook: "Facebook"
        case .custom: "Other (Kick…)"
        }
    }
    var enabledKey: String { "fluxarc.liveOn.\(rawValue)" }
    var serverKey: String { self == .custom ? "fluxarc.liveServer" : "fluxarc.liveServer.\(rawValue)" }
    var keyAccount: String { self == .custom ? "streamKey" : "streamKey.\(rawValue)" }
    var defaultServer: String {
        switch self {
        case .twitch: "rtmp://live.twitch.tv/app"
        case .youtube: "rtmps://a.rtmps.youtube.com/live2"
        case .facebook: "rtmps://live-api-s.facebook.com:443/rtmp"
        case .custom: ""
        }
    }
    var isOn: Bool { UserDefaults.standard.bool(forKey: enabledKey) }
    var server: String { UserDefaults.standard.string(forKey: serverKey) ?? defaultServer }
}
// End: LivePlatform

// MARK: - LiveKey
// Stream key, kept in SealedStore. Links: SealedStore.swift.
enum LiveKey {
    private static func query(_ account: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "io.unom.punktfunk.clone.live",
         kSecAttrAccount: account]
    }

    static func load(_ account: String) -> String {
        if let data = try? SealedStore.shared.read("live-" + account) { return String(decoding: data, as: UTF8.self) }
        var item: CFTypeRef?
        let status = SecItemCopyMatching(
            query(account).merging([kSecReturnData: true]) { $1 } as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return "" }
        try? SealedStore.shared.write(data, "live-" + account)
        return String(decoding: data, as: UTF8.self)
    }

    static func save(_ key: String, _ account: String) {
        SecItemDelete(query(account) as CFDictionary)
        do {
            if key.isEmpty { try SealedStore.shared.remove("live-" + account) }
            else { try SealedStore.shared.write(Data(key.utf8), "live-" + account) }
        } catch {
            guard !key.isEmpty else { return }
            SecItemAdd(query(account).merging([kSecValueData: Data(key.utf8)]) { $1 } as CFDictionary, nil)
        }
    }
}
// End: LiveKey

// MARK: - LivePlatformRow
// Row of one service.
private struct LivePlatformRow: View {
    let platform: LivePlatform
    @AppStorage private var on: Bool
    @AppStorage private var server: String
    @State private var key = ""
    @ObservedObject private var live = LiveStatus.shared

    init(_ platform: LivePlatform) {
        self.platform = platform
        _on = AppStorage(wrappedValue: false, platform.enabledKey)
        _server = AppStorage(wrappedValue: platform.defaultServer, platform.serverKey)
    }

    var body: some View {
        Toggle(platform.title, isOn: $on)
        if on {
            TextField(L10n.appleFluxServer, text: $server, prompt: Text("rtmp://…"))
            SecureField(L10n.appleFluxStreamKey, text: $key)
                .onChange(of: key) { old, new in
                    if new != LiveKey.load(platform.keyAccount) { LiveKey.save(new, platform.keyAccount) }
                }
                .onAppear { key = LiveKey.load(platform.keyAccount) }
        }
        if live.isOn, let status = live.platforms[platform.title] {
            Text(status).font(.caption).foregroundStyle(status == String(localized: L10n.appleFluxLive) ? Color.green : Color.red)
        }
    }
}
// End: LivePlatformRow

// MARK: - LiveSettingsSection
// Broadcast section in Settings.
struct LiveSettingsSection: View {
    @AppStorage(LiveQuality.key) private var quality = LiveQuality.p1080

    var body: some View {
        Section {
            ForEach(LivePlatform.allCases) { LivePlatformRow($0) }
        } header: {
            Text(L10n.appleFluxPlatforms)
        } footer: {
            Text("Every platform that is on gets the same picture at once; your upload has to carry "
                + "each of them. For Kick and others, paste the server address from their dashboard.")
        }
        Section {
            Picker(L10n.appleFluxQuality, selection: $quality) {
                ForEach(LiveQuality.allCases) { Text($0.title).tag($0) }
            }
            .padRow()
        } footer: {
            Text("While playing: Stream menu → Go Live. Viewers get the game picture and sound only, "
                + "without FluxArc's overlays. Your microphone is not sent.")
        }
    }
}
// End: LiveSettingsSection

// MARK: - LiveBadge
// Badge shown while live. Links: LiveBroadcaster.swift, PunktfunkConnection.swift.
struct LiveBadge: View {
    let connection: PunktfunkConnection?
    @ObservedObject private var live = LiveStatus.shared

    var body: some View {
        if let connection, label != nil,
           LiveBroadcaster.shared.isBroadcasting(connection) || !live.isOn {
            Label(label ?? "", systemImage: "dot.radiowaves.left.and.right")
                .font(.caption.weight(.bold))
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(live.state == .live ? Color.red : Color.black.opacity(0.6), in: Capsule())
                .foregroundStyle(.white)
                .padding(12)
                .allowsHitTesting(false)
        }
    }

    private var label: String? {
        switch live.state {
        case .off: nil
        case .connecting: String(localized: L10n.appleFluxConnecting)
        case .live: "LIVE"
        case .failed(let why): why
        }
    }
}
// End: LiveBadge
#endif
