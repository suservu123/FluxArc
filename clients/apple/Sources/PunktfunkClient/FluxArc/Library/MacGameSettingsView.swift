#if os(macOS)
import PunktfunkKit
import SwiftUI

// MARK: - MacGameSettingsView
// Settings saved for one game. Links: PadProfiles.swift, MacGameOverrides.swift, UpscaleQuality.swift,
// RefreshPicker.swift.
struct MacGameSettingsView: View {
    private typealias Resolution = MacGameOverrides.Resolution
    let host: StoredHost
    let game: GameEntry
    @Environment(\.dismiss) private var dismiss
    @State private var draft: MacGameOverrides
    @State private var profile: UUID?
    private let live: Bool
    @AppStorage(PadProfiles.defaultsKey) private var padData = Data()
    private var padKey: String { host.id.uuidString + "/" + game.id }

    init(host: StoredHost, game: GameEntry) {
        self.host = host
        self.game = game
        live = SessionModel.isStreaming(host.id, title: game.id)
        let pads = PadProfiles(data: UserDefaults.standard.data(forKey: PadProfiles.defaultsKey) ?? Data())
        _profile = State(initialValue: pads.games[host.id.uuidString + "/" + game.id])
        _draft = State(initialValue: .load(hostID: host.id, gameID: game.id))
    }

    private var sizes: [Resolution] {
        let family = SettingsOptions.family(width: 1920, height: 1080)
        var sizes = SettingsOptions.resolutionModes(family: family).map {
            Resolution(width: $0.w, height: $0.h)
        }
        if let saved = draft.resolution, !sizes.contains(saved) { sizes.append(saved) }
        return sizes
    }

    private func fits(_ upscaler: Upscaler) -> Bool {
        upscaler.fitsHere(width: draft.resolution?.width, height: draft.resolution?.height,
                          hz: draft.refreshHz.map { Int($0) })
    }

    private func strengthPicker(_ title: String, _ value: Binding<Double?>, _ steps: [Double]) -> some View {
        Picker(title, selection: value) {
            Text("Inherit").tag(Double?.none)
            ForEach(steps, id: \.self) { Text($0 == 0 ? "Off" : "\(Int($0 * 100))%").tag(Optional($0)) }
        }
    }


    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(game.title).font(.title2.bold()).lineLimit(2)
            Text(live ? "This game is streaming. The first group applies when you resume."
                : "Applies on this Mac to all presets for \(host.displayName) on the next launch.")
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Form {
                Section {
                    Picker("Upscaler", selection: Binding(
                        get: { draft.upscaler },
                        set: { if $0.flatMap(Upscaler.init).map(fits) ?? true { draft.upscaler = $0 } })) {
                        Text("Inherit").tag(String?.none)
                        ForEach(Upscaler.allCases, id: \.rawValue) {
                            Text($0.label(fits: fits($0))).tag(Optional($0.rawValue)).selectionDisabled(!fits($0))
                        }
                    }
                    strengthPicker("Sharpness", $draft.sharpness, [0, 0.25, 0.5, 0.75, 1])
                    Picker("Variable refresh on this display", selection: $draft.allowVRR) {
                        Text("Inherit").tag(Bool?.none)
                        Text("On").tag(Optional(true))
                        Text("Off").tag(Optional(false))
                    }
                    strengthPicker("Rumble strength", $draft.rumbleStrength, [0.5, 0.75, 1, 1.25, 1.5])
                    strengthPicker("Trigger strength", $draft.triggerStrength, [0, 0.5, 1, 1.5])
                    let profiles = PadProfiles(data: padData).profiles
                    if !profiles.isEmpty {
                        Picker("Input profile", selection: $profile) {
                            Text("Use controller settings").tag(UUID?.none)
                            ForEach(profiles) { item in Text(item.name).tag(Optional(item.id)) }
                        }
                    }
                }
                Section {
                    Picker("Resolution", selection: $draft.resolution) {
                        Text("Inherit").tag(Resolution?.none)
                        ForEach(sizes, id: \.self) { size in
                            Text(SettingsOptions.modeLabel(
                                size.width == 0 ? .native : .size, w: size.width, h: size.height))
                                .tag(Optional(size))
                        }
                    }
                    Picker("Upscaling quality", selection: $draft.upscale) {
                        Text("Inherit").tag(String?.none)
                        ForEach(UpscaleQuality.allCases, id: \.rawValue) {
                            Text($0.label).tag(Optional($0.rawValue))
                        }
                    }
                    RefreshPicker(title: "Stream refresh rate", hz: $draft.refreshHz, inherits: true)
                    Picker("Codec", selection: $draft.codec) {
                        Text("Inherit").tag(String?.none)
                        ForEach(SettingsOptions.codecs(current: draft.codec ?? "auto"), id: \.tag) {
                            Text($0.label).tag(Optional($0.tag))
                        }
                    }
                    Picker("Full chroma (4:4:4)", selection: $draft.enable444) {
                        Text("Inherit").tag(Bool?.none)
                        Text("On").tag(Optional(true))
                        Text("Off").tag(Optional(false))
                    }
                    Picker("Audio", selection: $draft.audioChannels) {
                        Text("Inherit").tag(Int?.none)
                        ForEach(SettingsOptions.audioChannels, id: \.tag) {
                            Text($0.label).tag(Optional($0.tag))
                        }
                    }
                    Picker("Bitrate", selection: $draft.bitrateKbps) {
                        Text("Inherit").tag(Int?.none)
                        ForEach(SettingsOptions.bitrateOptions(current: draft.bitrateKbps ?? 0), id: \.tag) {
                            Text($0.label).tag(Optional($0.tag))
                        }
                    }
                    Picker("HDR", selection: $draft.hdrEnabled) {
                        Text("Inherit").tag(Bool?.none)
                        Text("On").tag(Optional(true))
                        Text("Off").tag(Optional(false))
                    }
                    Picker("Virtual controller", selection: $draft.gamepadType) {
                        Text("Inherit").tag(Int?.none)
                        ForEach(SettingsOptions.padTypes(current: draft.gamepadType ?? 0), id: \.tag) {
                            Text($0.label).tag(Optional($0.tag))
                        }
                    }
                    Picker("Competitive mode", selection: $draft.competitive) {
                        Text("Inherit").tag(Bool?.none)
                        Text("On").tag(Optional(true))
                        Text("Off").tag(Optional(false))
                    }
                } header: {
                    if live {
                        Label("End the stream to edit these", systemImage: "lock.fill")
                            .font(.callout.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 10)
                    }
                }
                .disabled(live)
            }
            if draft.resolution != nil {
                Text("This size is the output. Without its own upscaling choice the stream is this size too.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Button("Reset All") { draft = MacGameOverrides(); profile = nil }
                    .disabled(live || (draft == MacGameOverrides() && profile == nil))
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save") {
                    var pads = PadProfiles(data: padData)
                    if pads.games[padKey] != profile {
                        pads.games[padKey] = profile
                        if let data = try? JSONEncoder().encode(pads) { padData = data }
                    }
                    draft.save(hostID: host.id, gameID: game.id)
                    dismiss()
                }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 450)
        .fixedSize(horizontal: false, vertical: true)
    }
}
// End: MacGameSettingsView
#endif
