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
            Toggle("FluxArc Filter (Experiment)", isOn: Binding(
                get: { mode != .off }, set: { mode = $0 ? .auto : .off }))
                .padRow()
            if mode != .off {
                Picker("Mode", selection: $mode) {
                    ForEach([NeuralMode.auto, .performance, .balanced, .quality], id: \.self) { Text($0.label).tag($0) }
                }
                .padRow()
            }
            note(installed ? summary : "This has no effect until you add the AI model yourself. FluxArc does not include it.")
            if !installed, mode == .off, problem == nil {
                DisclosureGroup(isExpanded: $showsModel) { chooser } label: { Text("Add the AI model").foldLabel($showsModel) }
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
                share("Filter Strength", $strength, upTo: 2)
                note("120% is a good balance. Higher can turn skin red or orange.")
                share("Character Detail", $character)
                share("Temporal Stability", $stability)
                note("Higher stability flickers less and reacts more slowly.")
                Toggle("Adaptive Performance", isOn: $adaptive).padding(.top, 8)
                note("Lowers the AI first when the GPU is busy, so frames stay on time.")
                Toggle("Debug FPS Overlay", isOn: $debug).padding(.top, 8)
                note("Adds the AI size and GPU times to the stream overlay. The added delay always shows.")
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
                case .success(0): problem = "No model found there. Choose a .dlssmodel file made by the guide, or the folder that holds it."
                case .success: problem = installed ? nil : "This build of FluxArc has no AI engine inside."
                }
            }
        }
    }

    private var chooser: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button(copying ? "Copying…" : "Choose Model…") { choosing = true }
                    .disabled(copying)
                Link("How to Get the Model…", destination: Self.modelGuide)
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
            note("The model stays on this Mac while the filter is off.")
            Button("Remove Model…", role: .destructive) { removing = true }
                .disabled(copying)
                .confirmationDialog("Remove the FluxArc Filter model from this Mac?", isPresented: $removing) {
                    Button("Remove Model", role: .destructive, action: remove)
                    Button("Cancel", role: .cancel) {}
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
        case .off: "Redraws skin, hair and cloth detail with AI on this Mac."
        case .performance: "Small model at 432p, the lightest on the GPU."
        case .balanced: "Large model at 432p."
        case .quality: "Large model at 540p. The most detail, updated less often."
        case .auto: "By stream size: Quality up to 1080p, Balanced up to 2K, Performance above 2K up to 4K."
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
