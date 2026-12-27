#if os(macOS)
import SceneKit
import XCTest
@testable import PunktfunkKit

@MainActor final class PadTouchTrailTests: XCTestCase {
    func testBothFingersLeaveATrailThatFadesOut() {
        let pad = SCNNode()
        let trail = PadTouchTrail(parent: pad)
        XCTAssertFalse(trail.isVisible)
        trail.draw([SIMD3(0, 0, 0), SIMD3(1, 0, 0)])
        trail.draw([SIMD3(0, 0.2, 0), SIMD3(1, 0.2, 0)])
        let lit = pad.childNodes.filter { $0.opacity > 0 }
        XCTAssertTrue(lit.contains { $0.simdPosition.x < 0.1 })
        XCTAssertTrue(lit.contains { $0.simdPosition.x > 0.9 })
        for _ in 0..<80 { trail.draw([nil, nil]) }
        XCTAssertFalse(trail.isVisible)
        XCTAssertTrue(pad.childNodes.allSatisfy { $0.opacity == 0 })
    }
}
#endif
