#if os(macOS)
import PunktfunkKit
import SwiftUI

struct MacGameSettingsView: View {
    private typealias Resolution = MacGameOverrides.Resolution
    let host: StoredHost
    let game: GameEntry
    @Environment(\.dismiss) private var dismiss
    @State private var draft: MacGameOverrides
    @State private var profile: UUID?
    @AppStorage(PadProfiles.defaultsKey) private var padData = Data()
    private var padKey: String { host.id.uuidString + "/" + game.id }

    init(host: StoredHost, game: GameEntry) {
        self.host = host
        self.game = game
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

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(game.title).font(.title2.bold()).lineLimit(2)
            Text("Applies on this Mac to all presets for \(host.displayName) on the next launch.")
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Form {
                Picker("Resolution", selection: $draft.resolution) {
                    Text("Inherit").tag(Resolution?.none)
                    ForEach(sizes, id: \.self) { size in
                        Text(SettingsOptions.modeLabel(
                            size.width == 0 ? .native : .size, w: size.width, h: size.height))
                            .tag(Optional(size))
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
                let profiles = PadProfiles(data: padData).profiles
                if !profiles.isEmpty {
                    Picker("Input profile", selection: $profile) {
                        Text("Use controller settings").tag(UUID?.none)
                        ForEach(profiles) { item in Text(item.name).tag(Optional(item.id)) }
                    }
                }
                Picker("Virtual controller", selection: $draft.gamepadType) {
                    Text("Inherit").tag(Int?.none)
                    ForEach(SettingsOptions.padTypes(current: draft.gamepadType ?? 0), id: \.tag) {
                        Text($0.label).tag(Optional($0.tag))
                    }
                }
            }
            if draft.resolution != nil {
                Text("Requests this size without window matching or preset scaling.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Button("Reset All") { draft = MacGameOverrides(); profile = nil }
                    .disabled(draft == MacGameOverrides() && profile == nil)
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
    }
}
#endif
