#if os(macOS)
import PunktfunkShared
import AppKit
import AVFoundation
import PunktfunkKit
import SwiftUI

// MARK: - LiveToolbarButton
// Toolbar button that opens the broadcast panel. Links: LiveControls.swift, DropPanel.swift.
struct LiveToolbarButton: View {
    @ObservedObject private var live = LiveStatus.shared
    @ObservedObject private var drop = LivePanelWindow.shared.drop

    var body: some View {
        Button { LivePanelWindow.shared.toggle() } label: {
            Image(systemName: "dot.radiowaves.left.and.right")
                .font(.system(size: 15, weight: .bold))
                .symbolEffect(.variableColor.iterative, isActive: live.state == .live)
                .symbolEffect(.pulse, isActive: live.state == .live)
                .foregroundStyle(live.state == .live ? Color.red : drop.isOpen ? Color.cyan : Color.white)
                .shadow(color: live.state == .live ? .red : drop.isOpen ? .cyan : .clear, radius: 5)
                .frame(width: 36, height: 36)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .modifier(Bubble(shape: Circle()))
        .scaleEffect(drop.isOpen ? 1.12 : 1)
        .animation(.spring(response: 0.55, dampingFraction: 0.55), value: drop.isOpen)
        .help(L10n.appleFluxGoLiveHelp)
        .accessibilityLabel(L10n.appleFluxLive)
    }
}
// End: LiveToolbarButton

// MARK: - LivePanelWindow
// The panel window and its preview surface. Links: LiveBroadcaster.swift, DropPanel.swift.
@MainActor
final class LivePanelWindow: NSObject, ObservableObject, NSWindowDelegate {
    static let shared = LivePanelWindow()
    let drop = DropPanel(width: 400, side: .right)
    @Published private(set) var outputOpen = false
    private var output: NSWindow?

    func toggleOutput(_ canvas: LiveBroadcaster.Canvas, fps: Int) {
        if let output { return output.close() }
        let window = NSWindow(
            contentRect: NSRect(x: 80, y: 80, width: 100, height: 100),
            styleMask: [.borderless, .resizable], backing: .buffered, defer: false)
        window.title = "FluxArc Output"
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = true
        window.backgroundColor = .black
        let view = NSView()
        view.wantsLayer = true
        view.layer?.contentsGravity = .resizeAspect
        window.contentView = view
        window.delegate = self
        window.orderFront(nil)
        output = window
        outputOpen = true
        updateOutput(canvas, fps: fps)
    }

    func updateOutput(_ canvas: LiveBroadcaster.Canvas, fps: Int) {
        guard let output, let view = output.contentView else { return }
        let scale = output.screen?.backingScaleFactor ?? 2
        let size = NSSize(width: CGFloat(canvas.width) / scale, height: CGFloat(canvas.height) / scale)
        output.contentAspectRatio = size
        if abs(output.frame.width / output.frame.height - size.width / size.height) > 0.01 {
            output.setContentSize(size)
        }
        LiveBroadcaster.shared.setOutput(canvas, fps: fps) { [weak view] image in
            nonisolated(unsafe) let image = image
            MainActor.assumeIsolated {
                view?.layer?.contents = image.flatMap { CVPixelBufferGetIOSurface($0)?.takeUnretainedValue() }
            }
        }
    }

    func toggle() {
        drop.toggle(LivePanel(), onHidden: { LiveBroadcaster.shared.setPreviewHidden($0) }) {
            LiveBroadcaster.shared.onPreview = nil
            LiveBroadcaster.shared.setPreview(nil)
            LiveBroadcaster.shared.setPreviewHidden(false)
            LiveBroadcaster.shared.watchLevels(nil)
        }
    }

    func windowWillClose(_ notification: Notification) {
        output = nil
        outputOpen = false
        LiveBroadcaster.shared.setOutput(nil, handler: nil)
    }
}

private struct PreviewSurface: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        view.layer?.contentsGravity = .resizeAspect
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        LiveBroadcaster.shared.onPreview = { [weak view] image, game in
            nonisolated(unsafe) let image = image
            MainActor.assumeIsolated {
                view?.layer?.contents = image.flatMap { CVPixelBufferGetIOSurface($0)?.takeUnretainedValue() }
                NotificationCenter.default.post(name: .livePreview, object: game)
            }
        }
    }
}

private extension Notification.Name {
    static let livePreview = Notification.Name("fluxarc.livePreview")
}
// End: LivePanelWindow

// MARK: - LivePanel
// Broadcast panel. Links: LiveControls.swift, LiveBroadcaster.swift, LiveLevels.swift, DropPanel.swift.
struct LivePanel: View {
    @ObservedObject private var live = LiveStatus.shared
    @ObservedObject private var window = LivePanelWindow.shared
    @AppStorage(LiveStatus.micKey) private var micOn = false
    @AppStorage(LiveStatus.micCleanKey) private var micClean = true
    @AppStorage(LiveStatus.micVolumeKey) private var micVolume = 1.0
    @AppStorage(LiveStatus.gameVolumeKey) private var gameVolume = 1.0
    @AppStorage(LiveFrame.key) private var shape = LiveFrame.wide
    @AppStorage(LiveFrame.widthKey) private var customWidth = 1920
    @AppStorage(LiveFrame.heightKey) private var customHeight = 1080
    @AppStorage(LiveStatus.hevcKey) private var hevc = false
    @AppStorage(LiveQuality.key) private var quality = LiveQuality.p1080
    @AppStorage("fluxarc.liveCamera") private var cameraOn = false
    @AppStorage("fluxarc.liveCameraID") private var cameraID = ""
    @AppStorage("fluxarc.liveCameraMirror") private var mirrored = true
    @AppStorage("fluxarc.liveCameraX") private var cameraX = 0.72
    @AppStorage("fluxarc.liveCameraY") private var cameraY = 0.7
    @AppStorage("fluxarc.liveCameraWidth") private var cameraWidth = 0.25
    @AppStorage("fluxarc.liveGameX") private var gameX = 0.0
    @AppStorage("fluxarc.liveGameY") private var gameY = 0.0
    @AppStorage("fluxarc.liveGameWidth") private var gameWidth = 0.0
    @State private var dragStart: LiveBroadcaster.Placement?
    @State private var hasSource = false
    @State private var platformsTab = false
    @State private var denied = false

    // MARK: - Layout
    // Main layout and volume. Links: LiveControls.swift, DropPanel.swift, LiveBroadcaster.swift.
    private var canvas: LiveBroadcaster.Canvas {
        _ = (customWidth, customHeight)
        return shape.canvas(quality.height)
    }

    var body: some View {
        DropSheet(panel: window.drop, title: String(localized: L10n.appleFluxGoLive), symbol: "dot.radiowaves.left.and.right") {
            content
        }
        .onAppear { apply(); LiveStatus.applyAudio() }
        .onChange(of: cameraOn) { apply() }
        .onChange(of: [micOn, micClean]) { LiveStatus.applyAudio() }
        .onChange(of: [micVolume, gameVolume]) { LiveStatus.applyAudio() }
        .onChange(of: shape) { apply() }
        .onChange(of: [customWidth, customHeight]) { apply() }
        .onChange(of: quality) { apply() }
        .onChange(of: cameraID) { apply() }
        .onChange(of: mirrored) { apply() }
        .onChange(of: [cameraX, cameraY, cameraWidth, gameX, gameY, gameWidth]) { apply() }
        .onReceive(NotificationCenter.default.publisher(for: .livePreview)) {
            hasSource = $0.object as? Bool == true
        }
    }

    private func volume(_ title: String, _ value: Binding<Double>) -> some View {
        LabeledContent(title) {
            Slider(value: value, in: 0...2)
            Text(verbatim: "\(Int((value.wrappedValue * 100).rounded()))%")
                .monospacedDigit().frame(width: 40, alignment: .trailing)
        }
    }
    // End: Layout

    // MARK: - Controls
    // Buttons, preview and game choice. Links: LiveBroadcaster.swift, LiveControls.swift,
    // LiveLevels.swift, CameraCapture.swift.
    private var content: some View {
        VStack(spacing: 0) {
            preview
            Picker(L10n.appleFluxTab, selection: $platformsTab) {
                Text(L10n.appleFluxStream).tag(false)
                Text(L10n.appleFluxPlatforms).tag(true)
            }
            .pickerStyle(.segmented).labelsHidden()
            .padding([.horizontal, .top])
            Form {
                if platformsTab {
                    LiveSettingsSection().disabled(live.isOn)
                } else {
                Section {
                    Toggle(L10n.appleFluxMicrophone, isOn: $micOn)
                    if micOn {
                        Toggle(L10n.appleFluxNoise, isOn: $micClean)
                        if micClean {
                            Button(L10n.appleFluxMicMode) {
                                AVCaptureDevice.showSystemUserInterface(.microphoneModes)
                            }
                        }
                        volume(String(localized: L10n.appleFluxMicVolume), $micVolume)
                    }
                    volume(String(localized: L10n.appleFluxGameVolume), $gameVolume)
                    LiveLevels(showsMic: micOn)
                    Picker(L10n.appleFluxFrame, selection: $shape) {
                        ForEach(LiveFrame.allCases) { Text($0.title).tag($0) }
                    }
                    if shape == .custom {
                        TextField(L10n.appleFluxWidth, value: $customWidth, format: .number.grouping(.never))
                        TextField(L10n.appleFluxHeight, value: $customHeight, format: .number.grouping(.never))
                    }
                    LabeledContent(String(localized: L10n.appleFluxSize), value: "\(canvas.width) × \(canvas.height)")
                    Picker("Codec", selection: $hevc) {
                        Text("H.264").tag(false)
                        Text("H.265 (YouTube)").tag(true)
                    }
                }
                .disabled(live.isOn)
                Section(L10n.appleFluxCamera) {
                    Toggle(L10n.appleFluxShowCamera, isOn: $cameraOn)
                    if cameraOn {
                        Picker(L10n.appleFluxDevice, selection: $cameraID) {
                            Text(L10n.appleFluxDefaultValue).tag("")
                            ForEach(CameraCapture.devices(), id: \.uniqueID) {
                                Text($0.localizedName).tag($0.uniqueID)
                            }
                        }
                        Toggle(L10n.appleFluxMirrorCamera, isOn: $mirrored)
                    }
                    if denied {
                        Text(L10n.appleFluxCameraOff)
                            .font(.caption).foregroundStyle(.red)
                    }
                }
                Section {
                    Button(window.outputOpen ? L10n.appleFluxCloseOutput : L10n.appleFluxOpenOutput) {
                        window.toggleOutput(canvas, fps: quality.fps)
                    }
                } header: {
                    Text(L10n.appleFluxCaptureApps)
                } footer: {
                    Text("A clean window with this layout. In OBS or TikTok LIVE Studio, add a window "
                        + "capture of \u{201C}FluxArc Output\u{201D}, and capture FluxArc's sound.")
                }
                Section(L10n.appleFluxLayout) {
                    Text(L10n.appleFluxDragBox)
                        .font(.caption).foregroundStyle(.secondary)
                    Button(L10n.appleFluxResetLayout) {
                        gameWidth = 0
                        (cameraX, cameraY, cameraWidth) = (0.72, 0.7, 0.25)
                    }
                }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            if case .failed(let why) = live.state {
                Text(why).font(.caption).foregroundStyle(.red).padding(.horizontal)
            }
            Button {
                live.toggleActive()
            } label: {
                Text(live.isOn ? L10n.appleFluxEndLive : L10n.appleFluxGoLive).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).tint(.red).controlSize(.large)
            .disabled(!live.isOn && !hasSource)
            .padding()
        }
    }

    private var preview: some View {
        ZStack {
            Color.black
            PreviewSurface()
            if !hasSource, !cameraOn {
                Text(L10n.appleFluxNoSource).foregroundStyle(.secondary)
            }
        }
        .aspectRatio(CGFloat(canvas.width) / CGFloat(canvas.height), contentMode: .fit)
        .overlay {
            GeometryReader { area in
                let aspects = LiveBroadcaster.shared.aspects
                ZStack(alignment: .topLeading) {
                    box(String(localized: L10n.appleFluxGame), aspect: aspects.game, in: area.size, placement: game(aspects.game)) {
                        (gameX, gameY, gameWidth) = ($0.x, $0.y, $0.width)
                    }
                    if cameraOn {
                        box(String(localized: L10n.appleFluxCamera), aspect: aspects.camera, in: area.size,
                            placement: .init(x: cameraX, y: cameraY, width: cameraWidth)
                        ) {
                            (cameraX, cameraY, cameraWidth) = ($0.x, $0.y, $0.width)
                        }
                    }
                }
            }
        }
        .frame(maxHeight: min(360, 350 * CGFloat(canvas.height) / CGFloat(canvas.width)))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .padding([.horizontal, .top])
    }

    private func game(_ aspect: Double) -> LiveBroadcaster.Placement {
        gameWidth > 0 ? .init(x: gameX, y: gameY, width: gameWidth) : .fit(aspect: aspect, canvas: canvas)
    }

    private func box(
        _ name: String, aspect: Double, in area: CGSize, placement: LiveBroadcaster.Placement,
        set: @escaping (LiveBroadcaster.Placement) -> Void
    ) -> some View {
        let pixels = placement.rect(canvas: canvas, aspect: aspect)
        let scale = area.width / CGFloat(canvas.width)
        let frame = CGRect(
            x: pixels.minX * scale, y: (CGFloat(canvas.height) - pixels.maxY) * scale,
            width: pixels.width * scale, height: pixels.height * scale)
        func drag(resize: Bool) -> some Gesture {
            DragGesture(coordinateSpace: .global)
                .onChanged { value in
                    let start = dragStart ?? .init(
                        x: frame.minX / area.width, y: frame.minY / area.height, width: frame.width / area.width)
                    dragStart = start
                    var next = start
                    if resize {
                        let widest = min(1 - start.x, (1 - start.y) * area.height * aspect / area.width)
                        next.width = max(min(start.width + value.translation.width / area.width, widest), 0.1)
                    } else {
                        let tall = start.width * area.width / aspect / area.height
                        next.x = min(max(start.x + value.translation.width / area.width, 0), max(1 - start.width, 0))
                        next.y = min(max(start.y + value.translation.height / area.height, 0), max(1 - tall, 0))
                    }
                    set(next)
                }
                .onEnded { _ in dragStart = nil }
        }
        return Rectangle()
            .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
            .background(Color.white.opacity(0.001))
            .overlay(alignment: .topLeading) {
                Text(name).font(.caption2).padding(3).background(.black.opacity(0.6)).foregroundStyle(.white)
            }
            .overlay(alignment: .bottomTrailing) {
                Circle().fill(Color.accentColor).frame(width: 14, height: 14)
                    .contentShape(Circle().inset(by: -6))
                    .gesture(drag(resize: true))
                    .accessibilityLabel("Resize \(name)")
            }
            .frame(width: frame.width, height: frame.height)
            .contentShape(Rectangle())
            .gesture(drag(resize: false))
            .offset(x: frame.minX, y: frame.minY)
            .accessibilityLabel("Move \(name)")
    }

    private func apply() {
        let broadcaster = LiveBroadcaster.shared
        broadcaster.setPreview(canvas)
        window.updateOutput(canvas, fps: quality.fps)
        broadcaster.setGame(gameWidth > 0 ? .init(x: gameX, y: gameY, width: gameWidth) : nil)
        let layout = LiveBroadcaster.Placement(x: cameraX, y: cameraY, width: cameraWidth)
        let device = cameraID.isEmpty ? nil : cameraID
        guard cameraOn else {
            denied = false
            return broadcaster.setCamera(on: false, device: device, layout: layout, mirrored: mirrored)
        }
        Task {
            let allowed = await AVCaptureDevice.requestAccess(for: .video)
            denied = !allowed
            guard cameraOn else { return }
            broadcaster.setCamera(on: allowed, device: device, layout: layout, mirrored: mirrored)
        }
    }
    // End: Controls
}
// End: LivePanel
#endif
