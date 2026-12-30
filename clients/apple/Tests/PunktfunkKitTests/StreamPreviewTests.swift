#if os(macOS)
import PunktfunkShared
import XCTest
@testable import PunktfunkKit

final class StreamPreviewTests: XCTestCase {
    private let macBook = (width: 3024, height: 1964, hz: 120)
    private let tv = (width: 3840, height: 2160, hz: 120)

    private func settings(_ change: (inout EffectiveSettings) -> Void) -> EffectiveSettings {
        var s = EffectiveSettings()
        change(&s)
        return s
    }

    private func upscaled(_ quality: UpscaleQuality, by upscaler: Upscaler, hz: Int = 0) -> EffectiveSettings {
        settings {
            ($0.width, $0.height, $0.refreshHz) = (3840, 2160, hz)
            ($0.upscaleQuality, $0.upscaleFactor, $0.upscaler) = (quality, quality.factor, upscaler)
        }
    }

    func testAPlainStreamKeepsItsShapeOnTheScreen() {
        let p = StreamPreview(settings { ($0.width, $0.height) = (1920, 1080) }, native: macBook, hdrScreen: true)
        XCTAssertEqual(p.stream, .init(1920, 1080))
        XCTAssertEqual(p.picture, .init(3024, 1701))
        XCTAssertEqual(p.hz, 120)
        XCTAssertEqual(p.upscaling, "Off")
    }

    func testQualityOnA4KScreen() {
        let p = StreamPreview(upscaled(.quality, by: .metalFX), native: tv, hdrScreen: false)
        XCTAssertEqual(p.stream, .init(2560, 1440))
        XCTAssertEqual(p.picture, .init(3840, 2160))
        XCTAssertEqual(p.upscaling, "MetalFX · Quality")
        XCTAssertNil(p.note)
        XCTAssertFalse(p.hdr, "an SDR screen gets an SDR stream")
    }

    func testMetalFXTakesOverWithAReason() {
        let heavy = StreamPreview(upscaled(.quality, by: .anime4K), native: tv, hdrScreen: false)
        XCTAssertEqual(heavy.upscaler, .metalFX)
        XCTAssertTrue(heavy.note?.contains("Anime4K is too heavy") == true)
        let light = StreamPreview(upscaled(.quality, by: .anime4K, hz: 60), native: tv, hdrScreen: false)
        XCTAssertEqual(light.upscaler, .anime4K)
        XCTAssertNil(light.note)
    }

    func testCompetitiveModeSaysWhyThereIsNoUpscaling() {
        var s = upscaled(.quality, by: .metalFX)
        s.prioritizeInput()
        let p = StreamPreview(s, native: tv, hdrScreen: true)
        XCTAssertEqual(p.stream, .init(3840, 2160))
        XCTAssertFalse(p.hdr)
        XCTAssertNotNil(p.note)
    }

    func testAWindowSizedStreamHasNoMadeUpNumbers() {
        let p = StreamPreview(settings { $0.matchWindow = true }, native: tv, hdrScreen: true)
        XCTAssertNil(p.stream)
        XCTAssertNil(p.picture)
        XCTAssertTrue(p.sizeNote?.contains("follows the window") == true)
    }

    func testRenderScaleDoesNotGuessWhatThePCCanDo() {
        let s = settings { ($0.width, $0.height, $0.renderScale) = (1920, 1080, 2) }
        let p = StreamPreview(s, native: tv, hdrScreen: false)
        XCTAssertEqual(p.stream, .init(3840, 2160))
        XCTAssertTrue(p.note?.contains(StreamPreview.Size(1920, 1080).text) == true)
        XCTAssertTrue(p.note?.contains("when it connects") == true)
        XCTAssertEqual(p.upscaling, "Off")
    }

    func testRenderScaleWithUpscalingWaitsForThePC() {
        var s = upscaled(.quality, by: .metalFX)
        (s.width, s.height, s.renderScale) = (1920, 1080, 2)
        let p = StreamPreview(s, native: tv, hdrScreen: false)
        XCTAssertEqual(p.stream, .init(2560, 1440))
        XCTAssertNotNil(p.note)
        XCTAssertNotNil(p.sizeNote)
    }

    func testA16By10ScreenShowsTheSmallerPictureButUpscalesToTheChosenSize() {
        let p = StreamPreview(upscaled(.quality, by: .metalFX), native: (3456, 2234, 120), hdrScreen: true)
        XCTAssertEqual(p.stream, .init(2560, 1440))
        XCTAssertEqual(p.picture, .init(3456, 1944))
        XCTAssertEqual(p.upscaling, "MetalFX · Quality")
        XCTAssertEqual(p.sizeNote?.replacingOccurrences(of: "\u{00A0}", with: " "), "The PC sends 2560 × 1440 and MetalFX enlarges it to 3840 × 2160. This Mac then fits it to 3456 × 1944.")
    }

    func testFillAndStretchUseTheWholeScreen() {
        for fit in [VideoFit.crop, .stretch] {
            let s = settings { ($0.width, $0.height, $0.videoFit) = (1920, 1080, fit.rawValue) }
            XCTAssertEqual(StreamPreview(s, native: macBook, hdrScreen: false).picture, .init(3024, 1964))
        }
    }

    func testMovingToAnotherScreenChangesTheAnswer() {
        let s = settings { ($0.width, $0.height) = (1920, 1080) }
        XCTAssertNotEqual(StreamPreview(s, native: macBook, hdrScreen: true), StreamPreview(s, native: tv, hdrScreen: true))
        XCTAssertEqual(StreamPreview(s, native: (1920, 1080, 60), hdrScreen: false).hz, 60)
    }

    func testAPresetChangesTheTarget() {
        var overlay = SettingsOverlay()
        (overlay.width, overlay.height, overlay.refreshHz) = (1280, 720, 60)
        let p = StreamPreview(EffectiveSettings().applying(overlay), native: tv, hdrScreen: false)
        XCTAssertEqual(p.stream, .init(1280, 720))
        XCTAssertEqual(p.hz, 60)
    }

    func testAGamesOwnSettingsChangeTheTarget() {
        var game = MacGameOverrides()
        game.upscale = UpscaleQuality.performance.rawValue
        var s = settings { ($0.width, $0.height) = (3840, 2160) }
        game.apply(to: &s)
        XCTAssertEqual(StreamPreview(s, native: tv, hdrScreen: false).stream, .init(1920, 1080))
    }

    func testCompetitiveModeLeavesTheSavedSettingsAlone() {
        let suite = "fluxarc.test.competitive"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("quality", forKey: DefaultsKey.upscaleQuality)
        defaults.set("anime4KS", forKey: Upscaler.key)
        defaults.set(0.4, forKey: Upscaler.sharpnessKey)
        let before = EffectiveSettings(defaults: defaults)
        var session = before
        session.prioritizeInput()
        XCTAssertEqual(session.upscaleQuality, .off)
        XCTAssertEqual(EffectiveSettings(defaults: defaults), before)
        XCTAssertEqual(before.upscaleQuality, .quality)
        XCTAssertEqual(before.upscaler, .anime4KS)
    }

    func testAirDropNeverClaimsToPauseWithoutTheHelper() {
        for permission in [AirRadio.Permission.off, .oldHelper, .failed] {
            XCTAssertNil(AirDropStatus(wanted: false, permission: permission, radio: .noHelper))
            XCTAssertEqual(AirDropStatus(wanted: false, permission: permission, radio: .restoreFailed)?.tone, .blocked)
            XCTAssertNil(AirDropStatus(wanted: false, permission: permission, radio: .restoreFailed)?.action)
        }
        for permission in [AirRadio.Permission.allowed, .needsApproval] {
            XCTAssertEqual(AirDropStatus(wanted: false, permission: permission, radio: .idle)?.action, .retry)
            let both = AirDropStatus(wanted: false, permission: permission, radio: .restoreFailed)
            XCTAssertEqual(both?.title, "Couldn't turn AirDrop back on")
            XCTAssertTrue(both?.detail.contains("permission") == true)
            XCTAssertEqual(both?.action, .retry)
            XCTAssertNil(AirDropStatus(wanted: true, permission: .allowed, radio: .restoreFailed)?.action)
        }
        for permission in [AirRadio.Permission.off, .oldHelper, .needsApproval, .failed] {
            let status = AirDropStatus(wanted: true, permission: permission, radio: .paused)
            XCTAssertEqual(status?.tone, .blocked)
            XCTAssertNotNil(status?.action)
            XCTAssertTrue(status?.title.hasPrefix("Not active") == true)
        }
        XCTAssertEqual(AirDropStatus(wanted: true, permission: .allowed, radio: .paused)?.tone, .active)
        XCTAssertEqual(AirDropStatus(wanted: true, permission: .allowed, radio: .waiting)?.tone, .quiet)
        XCTAssertEqual(AirDropStatus(wanted: true, permission: .allowed, radio: .noHelper)?.tone, .blocked)
    }
}
#endif
