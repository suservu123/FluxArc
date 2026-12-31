#if os(macOS)
import Foundation

// MARK: - StreamPreview
// Computes the sizes the preview shows. Links: UpscaleQuality.swift, EffectiveSettings.swift,
// VideoFit.swift.
public struct StreamPreview: Equatable, Sendable {
    public struct Size: Equatable, Sendable {
        public let width: Int, height: Int
        public init(_ width: Int, _ height: Int) { self.width = width; self.height = height }
        public var text: String { "\(width)\u{00A0}×\u{00A0}\(height)" }
    }

    public let stream: Size?
    public let picture: Size?
    public let hz: Int
    public let upscaler: Upscaler?
    public let upscaling: String
    public let note: String?
    public let sizeNote: String?
    public let hdr: Bool

    public init(_ settings: EffectiveSettings, native: (width: Int, height: Int, hz: Int), hdrScreen: Bool) {
        let mode = settings.streamMode(native: native)
        let hz = Int(mode.hz)
        self.hz = hz
        hdr = settings.hdrEnabled && hdrScreen
        let drawn = Size(Int(mode.width), Int(mode.height))
        let view = settings.streamView(native: native, mode: mode).map { Size(Int($0.width), Int($0.height)) }

        if settings.matchWindow {
            (stream, picture) = (nil, nil)
            sizeNote = "The stream follows the window, so this size isn't used."
            let fits = settings.upscaler.fits(width: native.width, height: native.height, hz: Double(hz))
            let on = settings.upscaleQuality != .off
            upscaler = on ? (fits ? settings.upscaler : .metalFX) : nil
            upscaling = upscaler.map { "\($0.label) · \(settings.upscaleQuality.name)" } ?? "Off"
            note = !on ? Self.offNote(settings) : fits ? nil
                : "In a window that fills the screen, \(settings.upscaler.label) is too heavy at \(hz) Hz and MetalFX takes over."
            return
        }

        let answers = [drawn, view].compactMap { $0 }.map { Outcome(settings, decoded: $0, native: native, hz: hz) }
        let first = answers[0]
        stream = drawn
        picture = first.shown
        let agree = answers.allSatisfy { $0.upscaler == first.upscaler }
        upscaler = agree ? first.upscaler : nil
        upscaling = !agree ? "Depends on the PC"
            : first.upscaler.map { "\($0.label) · \(settings.upscaleQuality.name)" }
            ?? (settings.upscaleQuality == .off ? "Off" : "Not used")

        if let view {
            note = "The PC draws \(drawn.text). A PC that can shrink it sends \(view.text), others send it whole. FluxArc learns which when it connects."
            sizeNote = "Render scale is on: the PC draws \(drawn.text) for this size."
        } else {
            note = first.reason ?? Self.offNote(settings)
            let shown = first.shown == first.output ? "" : " This Mac then fits it to \(first.shown.text)."
            if let used = first.upscaler {
                sizeNote = "The PC sends \(drawn.text) and \(used.label) enlarges it to \(first.output.text).\(shown)"
            } else if first.shown != drawn {
                sizeNote = "The PC sends \(drawn.text). This Mac fits it to \(first.shown.text)."
            } else {
                sizeNote = nil
            }
        }
    }

    private static func offNote(_ settings: EffectiveSettings) -> String? {
        settings.competitive ? "Competitive Mode turns upscaling and HDR off." : nil
    }

    private struct Outcome {
        let shown: Size, output: Size
        var upscaler: Upscaler?
        var reason: String?

        init(_ settings: EffectiveSettings, decoded: Size, native: (width: Int, height: Int, hz: Int), hz: Int) {
            let place = VideoFit(name: settings.videoFit)
                .place(view: (native.width, native.height), frame: (decoded.width, decoded.height))
            shown = Size(place.dstWidth, place.dstHeight)
            let fixed = settings.fixedUpscaleOutput(decodedWidth: decoded.width, decodedHeight: decoded.height)
            output = fixed.map { Size(Int($0.width), Int($0.height)) } ?? shown
            guard settings.upscaleQuality != .off else { return }
            guard Double(output.width) >= Double(decoded.width) * 1.2 else {
                reason = "The stream is already close to the size it's shown at, so there is nothing to upscale."
                return
            }
            let shape = Double(output.width) / Double(output.height) - Double(decoded.width) / Double(decoded.height)
            guard abs(shape) < 0.01 else {
                reason = "Upscaling keeps the stream's shape. Set Picture fit to Fit to use it here."
                return
            }
            let fits = settings.upscaler.fits(width: output.width, height: output.height, hz: Double(hz))
            upscaler = fits ? settings.upscaler : .metalFX
            if !fits {
                reason = "\(settings.upscaler.label) is too heavy for \(output.text) at \(hz) Hz, so MetalFX takes over."
            }
        }
    }
}
// End: StreamPreview
#endif
