#if os(macOS)
import PunktfunkKit
import PunktfunkShared
import SwiftUI

// MARK: - NeuralRow
// FluxArc Filter settings: model choice, removal and strength. Links: NeuralSettings.swift,
// NeuralEngine.swift, NeuralStage.swift.
struct NeuralRow: View {
    @AppStorage(NeuralSettings.modeKey) private var mode = NeuralMode.off
    @AppStorage(NeuralSettings.strengthKey) private var strength = NeuralSettings().strength
    @AppStorage(NeuralSettings.characterKey) private var character = NeuralSettings().characterDetail
    @AppStorage(NeuralSettings.stabilityKey) private var stability = NeuralSettings().stability
    @AppStorage(NeuralSettings.adaptiveKey) private var adaptive = NeuralSettings().adaptive
    @AppStorage(NeuralSettings.debugKey) private var debug = NeuralSettings().debugOverlay

    @State private var installed = NeuralStage.isInstalled
    @State private var size = NeuralModels.size
    @State private var removing = false
    @State private var choosing = false
    @State private var showsModel = false
    @State private var copying = false
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(L10n.appleFluxFilterTitle, isOn: Binding(
                get: { mode != .off }, set: { mode = $0 ? .auto : .off }))
                .padRow()
            if mode != .off {
                Picker(L10n.appleFluxMode, selection: $mode) {
                    ForEach([NeuralMode.auto, .performance, .balanced, .quality], id: \.self) { Text($0.label).tag($0) }
                }
                .padRow()
            }
            note(installed ? summary : String(localized: L10n.appleFluxModelNeeded))
            if !installed, mode == .off, problem == nil {
                DisclosureGroup(isExpanded: $showsModel) { chooser } label: { Text(L10n.appleFluxAddModel).foldLabel($showsModel) }
            } else if !installed {
                chooser
            }
            if size > 0 {
                DisclosureGroup(isExpanded: $showsModel) { removal } label: {
                    Label("Model installed · \(size.formatted(.byteCount(style: .file)))", systemImage: "checkmark.circle")
                        .foldLabel($showsModel)
                }
            }
            if let problem { Text(problem).settingNote().foregroundStyle(.orange) }
            if mode != .off {
                share(String(localized: L10n.appleFluxFilterStrength), $strength, upTo: 2)
                note(String(localized: L10n.appleFluxStrengthNote))
                share(String(localized: L10n.appleFluxCharacterDetail), $character)
                share(String(localized: L10n.appleFluxTemporal), $stability)
                note(String(localized: L10n.appleFluxTemporalNote))
                Toggle(L10n.appleFluxAdaptive, isOn: $adaptive).padding(.top, 8)
                note(String(localized: L10n.appleFluxAdaptiveNote))
                Toggle(L10n.appleFluxDebugFps, isOn: $debug).padding(.top, 8)
                note(String(localized: L10n.appleFluxDebugFpsNote))
            }
        }
        .padding(.vertical, 5)
        .settingBadge("wand.and.stars", .indigo)
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.folder]) { result in
            guard case .success(let folder) = result else { return }
            copying = true
            problem = nil
            Task {
                let found = await Task.detached {
                    let open = folder.startAccessingSecurityScopedResource()
                    defer { if open { folder.stopAccessingSecurityScopedResource() } }
                    return Result { try NeuralModels.copy(from: folder) }
                }.value
                copying = false
                installed = NeuralStage.isInstalled
                size = NeuralModels.size
                switch found {
                case .failure(let error): problem = error.localizedDescription
                case .success(0): problem = String(localized: L10n.appleFluxNoModelThere)
                case .success: problem = installed ? nil : String(localized: L10n.appleFluxNoEngine)
                }
            }
        }
    }

    private var chooser: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button(copying ? L10n.appleFluxCopying : L10n.appleFluxChooseModel) { choosing = true }
                    .disabled(copying)
                Link(L10n.appleFluxHowGetModel, destination: Self.modelGuide)
            }
            note("The model belongs to NVIDIA, so there is no download here. You have to find your own copy of "
                + "nvngx_dlssnr.dll, which comes with games that support DLSS 5.")
            note("Supported versions of nvngx_dlssnr.dll:\n"
                + "• 310.9.16.0: all modes (recommended)\n"
                + "• 310.8.0.0: large model only, so Performance is heavier")
            note("The guide turns that file into .dlssmodel files. Choose one of them, or the folder that holds them.")
        }
        .padding(.top, 6)
    }

    private var removal: some View {
        VStack(alignment: .leading, spacing: 6) {
            note(String(localized: L10n.appleFluxModelStays))
            Button(L10n.appleFluxRemoveModelDots, role: .destructive) { removing = true }
                .disabled(copying)
                .confirmationDialog(L10n.appleFluxRemoveModelAsk, isPresented: $removing) {
                    Button(L10n.appleFluxRemoveModel, role: .destructive, action: remove)
                    Button(L10n.commonCancel, role: .cancel) {}
                } message: {
                    Text("This turns the filter off and frees \(size.formatted(.byteCount(style: .file))). "
                        + "To use it again, choose the model again.")
                }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 6)
    }

    private func remove() {
        problem = nil
        do {
            try NeuralModels.remove()
            mode = .off
        } catch {
            problem = error.localizedDescription
        }
        installed = NeuralStage.isInstalled
        size = NeuralModels.size
    }

    private static let modelGuide = URL(string: "https://github.com/iamwavecut/MLX-DLSS#weights")!

    private var summary: String {
        switch mode {
        case .off: String(localized: L10n.appleFluxModeRedraw)
        case .performance: String(localized: L10n.appleFluxModeSmall)
        case .balanced: String(localized: L10n.appleFluxModeLarge432)
        case .quality: String(localized: L10n.appleFluxModeLarge540)
        case .auto: String(localized: L10n.appleFluxModeAuto)
        }
    }

    private func share(_ name: String, _ value: Binding<Double>, upTo most: Double = 1) -> some View {
        Slider(value: value, in: 0...most) { Text("\(name) · \(Int((value.wrappedValue * 100).rounded()))%") }
            .padding(.top, 8)
    }

    private func note(_ text: String) -> some View {
        Text(text).settingNote()
    }
}
// End: NeuralRow
#endif
