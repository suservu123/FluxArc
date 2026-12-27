#if os(macOS)
import XCTest
@testable import PunktfunkShared

final class AdaptiveStreamTests: XCTestCase {
    func testFourKOutputNegotiatesLowerStream() throws {
        let id = "AdaptiveStreamTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: id))
        defer { defaults.removePersistentDomain(forName: id) }
        defaults.set(false, forKey: DefaultsKey.matchWindow)
        defaults.set(3840, forKey: DefaultsKey.streamWidth)
        defaults.set(2160, forKey: DefaultsKey.streamHeight)
        defaults.set(1.0, forKey: DefaultsKey.renderScale)
        let native = (width: 3456, height: 2234, hz: 60)
        let cases: [(UpscaleQuality, UInt32, UInt32)] = [
            (.off,3840,2160), (.ultraQuality,2952,1660), (.quality,2560,1440),
            (.balanced,2258,1270), (.performance,1920,1080)
        ]
        for (preset,w,h) in cases {
            defaults.set(preset.rawValue, forKey: DefaultsKey.upscaleQuality)
            let settings = EffectiveSettings(defaults: defaults)
            let mode = settings.streamMode(native: native)
            let picture = settings.streamPicture(native: native)
            XCTAssertEqual([mode.width,mode.height],[w,h],preset.rawValue)
            XCTAssertEqual([picture.width,picture.height],[w,h],preset.rawValue)
            let target = settings.fixedUpscaleOutput(decodedWidth: Int(w), decodedHeight: Int(h))
            if preset == .off {
                XCTAssertNil(target)
            } else {
                XCTAssertEqual(target?.width,3840)
                XCTAssertEqual(target?.height,2160)
                var window = settings
                window.matchWindow = true
                XCTAssertNil(window.fixedUpscaleOutput(decodedWidth: Int(w), decodedHeight: Int(h)))
                XCTAssertNil(settings.fixedUpscaleOutput(decodedWidth: 640, decodedHeight: 480))
            }
            XCTAssertEqual([settings.width,settings.height],[3840,2160])
        }
    }
}
#endif
