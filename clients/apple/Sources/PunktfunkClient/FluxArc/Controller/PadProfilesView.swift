#if os(macOS)
import PunktfunkShared
import SwiftUI
import GameController
import PunktfunkKit

// MARK: - PadProfilesView
// Editor of controller profiles. Links: PadProfiles.swift, ControllerTestView.swift, GamepadManager.swift.
@MainActor
struct PadProfilesView: View {
    @ObservedObject private var manager = GamepadManager.shared
    @AppStorage(PadProfiles.defaultsKey) private var data = Data()
    @State private var editing: UUID?
    @State private var confirmingDelete = false
    @State private var swapping = false
    private let gameID: String?

    init(gameID: String? = nil) { self.gameID = gameID }

    private var library: PadProfiles { PadProfiles(data: data) }

    private func update(_ change: (inout PadProfiles) -> Void) {
        var value = library
        change(&value)
        if let encoded = try? JSONEncoder().encode(value) { data = encoded }
    }

    var body: some View {
        let saved = library
        Section(L10n.appleFluxPadProfiles) {
            if let gameID {
                selection(String(localized: L10n.appleFluxAllControllers), saved: saved, current: saved.games[gameID],
                          fallback: String(localized: L10n.appleFluxUseController)) { id in
                    update { $0.games[gameID] = id }
                }
            } else {
                let pads = manager.controllers.filter(\.isExtended)
                if pads.isEmpty {
                    Text(L10n.appleFluxConnectPad).foregroundStyle(.secondary)
                }
                ForEach(pads) { pad in
                    let duplicates = pads.filter { $0.name == pad.name }
                    let index = (duplicates.firstIndex(of: pad) ?? 0) + 1
                    let label = duplicates.count > 1 ? "\(pad.name) (\(index))" : pad.name
                    selection(label, saved: saved, current: saved.controllers[pad.id],
                              fallback: String(localized: L10n.appleFluxDefaultValue)) { id in
                        update { $0.controllers[pad.id] = id }
                    }
                }
                HStack {
                    if let first = saved.profiles.first {
                        Picker(L10n.appleFluxEditProfile, selection: Binding(
                            get: { editing ?? first.id }, set: { editing = $0 }
                        )) {
                            ForEach(saved.profiles) { Text($0.name).tag($0.id) }
                        }
                    }
                    Button("New profile", systemImage: "plus") {
                        let profile = PadProfile(name: "Profile \(saved.profiles.count + 1)")
                        update { $0.profiles.append(profile) }
                        editing = profile.id
                    }
                }
                if let profile = saved.profiles.first(where: { $0.id == editing }) ?? saved.profiles.first {
                    editor(Binding(get: { library.profiles.first { $0.id == profile.id } ?? profile },
                                   set: { changed in
                        update { value in
                            if let i = value.profiles.firstIndex(where: { $0.id == changed.id }) {
                                value.profiles[i] = changed
                            }
                        }
                    }))
                }
            }
            Text(L10n.appleFluxProfileNote)
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func selection(_ label: String, saved: PadProfiles, current: UUID?,
                           fallback: String, set: @escaping @MainActor @Sendable (UUID?) -> Void) -> some View {
        Picker(label, selection: Binding(get: { current }, set: set)) {
            Text(fallback).tag(nil as UUID?)
            ForEach(saved.profiles) { Text($0.name).tag(Optional($0.id)) }
        }
    }

    private func legend(for profile: UUID) -> [String: String] {
        let saved = library
        let pad = manager.controllers.first { saved.controllers[$0.id] == profile } ?? manager.active
        guard let pad, let extended = pad.controller.extendedGamepad else { return [:] }
        let n = ControllerTestView.PadLabels.of(extended, category: pad.productCategory)
        return ["A": n.bottom, "B": n.right, "X": n.left, "Y": n.top,
                "LB": n.l1, "RB": n.r1, "Start": n.menu, "Back": n.options]
    }

    @ViewBuilder
    private func editor(_ profile: Binding<PadProfile>) -> some View {
        TextField(String(localized: L10n.appleFluxPadName), text: profile.name)
        tuning(String(localized: L10n.appleFluxStickDeadzone), profile.deadzone, 0...0.5)
        tuning(String(localized: L10n.appleFluxSensitivity), profile.sensitivity, 0.25...2)
        let labels = legend(for: profile.wrappedValue.id)
        DisclosureGroup(isExpanded: $swapping) {
            Text(L10n.appleFluxSwapNote)
                .font(.caption).foregroundStyle(.secondary)
            ForEach(PadProfile.buttons, id: \.bit) { source in
                Picker(labels[source.label] ?? source.label, selection: Binding(
                    get: { profile.wrappedValue.output(for: source.bit) },
                    set: { profile.wrappedValue.assign(source.bit, to: $0) }
                )) {
                    ForEach(PadProfile.buttons, id: \.bit) { Text(labels[$0.label] ?? $0.label).tag($0.bit) }
                }
            }
            Button(L10n.appleFluxResetButtons) { profile.wrappedValue.resetButtons() }
        } label: {
            #if os(macOS)
            Text(L10n.appleFluxSwapButtons).foldLabel($swapping)
            #else
            Text(L10n.appleFluxSwapButtons)
            #endif
        }
        Button(L10n.appleFluxDeleteProfile, role: .destructive) { confirmingDelete = true }
            .confirmationDialog(L10n.appleFluxDeleteProfileAsk, isPresented: $confirmingDelete) {
                Button(L10n.commonDelete, role: .destructive) {
                    update { $0.remove(profile.wrappedValue.id) }
                    editing = nil
                }
            }
    }

    private func tuning(_ label: String, _ value: Binding<Float>, _ range: ClosedRange<Float>) -> some View {
        LabeledContent(label) {
            Slider(value: value, in: range, step: 0.01)
            Text(value.wrappedValue, format: .percent.precision(.fractionLength(0)))
                .monospacedDigit().frame(width: 52, alignment: .trailing)
        }
    }
}
// End: PadProfilesView
#endif
