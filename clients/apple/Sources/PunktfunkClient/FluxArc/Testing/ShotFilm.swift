#if DEBUG && os(macOS)
import AppKit
import ScreenCaptureKit

// MARK: - ShotFilm
// Records frames of the app for the intro video.
@available(macOS 15, *)
@MainActor
final class ShotFilm: NSObject, SCRecordingOutputDelegate, SCStreamDelegate {
    static var current: ShotFilm?
    private var stream: SCStream?

    static func filter(for window: NSWindow) async throws -> SCContentFilter {
        let content = try await SCShareableContent.currentProcess
        guard let own = content.windows.first(where: { $0.windowID == CGWindowID(window.windowNumber) }) else {
            throw CocoaError(.fileNoSuchFile)
        }
        return SCContentFilter(desktopIndependentWindow: own)
    }

    static func setup(_ window: NSWindow) -> SCStreamConfiguration {
        let setup = SCStreamConfiguration()
        let scale = window.backingScaleFactor
        setup.width = Int(window.frame.width * scale)
        setup.height = Int(window.frame.height * scale)
        setup.includeChildWindows = true
        setup.ignoreShadowsSingleWindow = true
        setup.showsCursor = false
        setup.minimumFrameInterval = CMTime(value: 1, timescale: 60)
        return setup
    }

    func start(_ window: NSWindow, to url: URL) async throws {
        try? FileManager.default.removeItem(at: url)
        let stream = SCStream(filter: try await Self.filter(for: window), configuration: Self.setup(window), delegate: self)
        let file = SCRecordingOutputConfiguration()
        file.outputURL = url
        file.outputFileType = .mp4
        try stream.addRecordingOutput(SCRecordingOutput(configuration: file, delegate: self))
        try await stream.startCapture()
        self.stream = stream
    }

    func stop() async throws { try await stream?.stopCapture() }

    static func still(_ window: NSWindow, to url: URL) async throws {
        let picture = try await SCScreenshotManager.captureImage(
            contentFilter: try await filter(for: window), configuration: setup(window))
        guard let file = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(file, picture, nil)
        CGImageDestinationFinalize(file)
    }
}
// End: ShotFilm
#endif
