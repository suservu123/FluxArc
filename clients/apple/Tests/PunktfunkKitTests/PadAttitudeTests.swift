import XCTest
import simd
@testable import PunktfunkKit

final class PadAttitudeTests: XCTestCase {
    func testGyroTurnsAndGravityLevels() {
        var pad = PadAttitude()
        for _ in 0..<100 { pad.update(gyro: SIMD3(0, 0, .pi / 2), accel: SIMD3(0, 0, -1), dt: 0.01) }
        let right = pad.q.act(SIMD3(1, 0, 0))
        XCTAssertEqual(right.y, 1, accuracy: 0.01)
        pad.reset()
        for _ in 0..<600 { pad.update(gyro: .zero, accel: SIMD3(-1, 0, 0), dt: 0.01) }
        XCTAssertEqual(simd_dot(pad.q.inverse.act(SIMD3(0, 0, -1)), SIMD3(-1, 0, 0)), 1, accuracy: 0.01)
    }
}
