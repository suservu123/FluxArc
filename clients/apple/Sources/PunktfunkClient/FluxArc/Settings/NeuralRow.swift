#if os(macOS)
import PunktfunkKit
import PunktfunkShared
import SwiftUI

struct NeuralRow: View {
    @AppStorage(NeuralSettings.modeKey) private var mode = NeuralMode.off
    @AppStorage(NeuralSettings.strengthKey) private var strength = NeuralSettings().strength
    @AppStorage(NeuralSettings.characterKey) private var character = NeuralSettings().characterDetail
    @AppStorage(NeuralSettings.stabilityKey) private var stability = NeuralSettings().stability
    @AppStorage(NeuralSettings.adaptiveKey) private var adaptive = NeuralSettings().adaptive
    @AppStorage(NeuralSettings.debugKey) private var debug = NeuralSettings().debugOverlay

    @State private var installed = NeuralStage.isInstalled
    @State private var choosing = false
    @State private var copying = false
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("FluxArc Neural Rendering (Experiment)", isOn: Binding(
                get: { mode != .off }, set: { mode = $0 ? .auto : .off }))
                .padRow()
            if mode != .off {
                Picker("Mode", selection: $mode) {
                    ForEach([NeuralMode.auto, .performance, .balanced, .quality], id: \.self) { Text($0.label).tag($0) }
                }
                .padRow()
            }
            note(installed ? summary : "The AI model is not in FluxArc yet, so this has no effect.")
            if !installed {
                HStack {
                    Button(copying ? "Copying…" : "Choose Model Folder…") { choosing = true }
                        .disabled(copying)
                    Link("Get Model (518 MB)…", destination: Self.modelGuide)
                }
                note("NVIDIA does not offer the model on its own. The page shows how to make it from your copy of nvngx_dlssnr.dll.")
                if let problem { Text(problem).font(.caption).foregroundStyle(.orange) }
            }
            if mode != .off {
                share("Neural Strength", $strength, upTo: 2)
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
                switch found {
                case .failure(let error): problem = error.localizedDescription
                case .success(0): problem = "That folder has no Small.dlssmodel or HT.dlssmodel."
                case .success: problem = installed ? nil : "This build of FluxArc has no AI engine inside."
                }
            }
        }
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
        Text(text).font(.caption).foregroundStyle(.secondary)
    }
}
#endif
