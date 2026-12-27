#if os(macOS)
import XCTest
import SceneKit
import AppKit
@testable import PunktfunkKit

final class PadWaveTests: XCTestCase {
    @MainActor func testIndependentChannelsAndDecay() throws {
        let m = PadScene(isEdge: true)
        let feedback = PadFeedback()
        feedback.motors.x = 0.8
        let t = CACurrentMediaTime()
        let s = feedback.sample(t)
        m.drawFeedback(s, time: t, reduced: false)
        let root = try XCTUnwrap(m.scene.rootNode.childNode(withName: "Pad waves", recursively: true))
        XCTAssertEqual(root.childNode(withName: "motor-L", recursively: true)?.isHidden, false)
        XCTAssertEqual(root.childNode(withName: "motor-R", recursively: true)?.isHidden, true)
        XCTAssertEqual(root.childNodes.count, 3)
        feedback.play(nil, speaker: true)
        XCTAssertGreaterThan(feedback.sample(CACurrentMediaTime() + 0.08).level, 0)
        feedback.reset()
        for i in 1...40 { m.drawFeedback(.init(), time: t + Double(i) / 40, reduced: false) }
        XCTAssertTrue(root.isHidden)
    }

    @MainActor private func points(_ root: SCNNode, in space: SCNNode) -> [SIMD3<Float>] {
        var out: [SIMD3<Float>] = []
        root.enumerateHierarchy { node, _ in
            if node.name == "Pad waves" || node.isHidden { return }
            guard let source = node.geometry?.sources(for: .vertex).first, source.bytesPerComponent == 4 else { return }
            let m = node.simdConvertTransform(matrix_identity_float4x4, to: space)
            source.data.withUnsafeBytes { raw in
                for i in 0..<source.vectorCount {
                    let o = source.dataOffset + i * source.dataStride
                    let p = SIMD4<Float>(raw.loadUnaligned(fromByteOffset: o, as: Float.self), raw.loadUnaligned(fromByteOffset: o + 4, as: Float.self), raw.loadUnaligned(fromByteOffset: o + 8, as: Float.self), 1)
                    let q = m * p
                    out.append(SIMD3(q.x, q.y, q.z))
                }
            }
        }
        return out
    }
    @MainActor func testRumbleStartsAtTheGripOfTheMotorThatRuns() throws {
        for model in PadPartModel.all {
            let pad = PadPartScene(model, loaded: try XCTUnwrap(PadPartCacheProbe.load(model)))
            pad.drawFeedback(PadSignal(motors: SIMD2(1, 1)), time: 1, reduced: false)
            let root = try XCTUnwrap(pad.scene.rootNode.childNode(withName: "Pad waves", recursively: true))
            let holder = try XCTUnwrap(root.parent)
            let all = points(try XCTUnwrap(holder.parent), in: holder)
            let low = try XCTUnwrap(all.map(\.y).min()), high = try XCTUnwrap(all.map(\.y).max())
            for (name, side) in [("motor-L", Float(1)), ("motor-R", -1)] {
                let tip = all.filter { $0.x * side > 0 && $0.y < low + 0.08 * (high - low) }
                let centre = (tip.reduce(tip[0]) { simd_min($0, $1) } + tip.reduce(tip[0]) { simd_max($0, $1) }) / 2
                let sense = PadWaves.senseTip * SIMD3(side, 1, 1)
                let at = sense + (try XCTUnwrap(root.childNode(withName: name, recursively: true))).simdPosition
                XCTAssertLessThan(simd_distance(at, centre), 4, "\(model.file) \(name)")
                XCTAssertLessThan(holder.simdConvertPosition(at, to: nil).x * side, 0, "\(model.file) \(name)")
            }
        }
    }

    @MainActor func testAPadWithOneMotorShakesAsAWhole() throws {
        for (model, both) in [(PadPartModel.gameCube, true), (.xbox, false)] {
            let pad = PadPartScene(model, loaded: try XCTUnwrap(PadPartCacheProbe.load(model)))
            pad.drawFeedback(PadSignal(motors: SIMD2(1, 0)), time: 1, reduced: false)
            let right = pad.scene.rootNode.childNode(withName: "motor-R", recursively: true)
            XCTAssertEqual(right?.isHidden, !both, model.file)
        }
    }

    @MainActor func testRender() throws {
        guard ProcessInfo.processInfo.environment["PAD_RENDER"] == "1" else { return }
        let pad = PadScene(isEdge: true)
        let r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        r.scene = pad.scene
        r.pointOfView = pad.camera
        pad.scene.background.contents = NSColor(srgbRed: 0.055, green: 0.064, blue: 0.111, alpha: 1)
        var p = PadPose()
        p.light = SIMD3(0.15, 0.5, 1)
        p.r2 = 0.65
        for i in 0..<4 {
            var s = PadSignal()
            s.motors = SIMD2(0.92, 0.6)
            s.level = 0.65
            p.angle = i
            pad.apply(.init(ix: 0, iy: 0, iz: 0, r: 1), p)
            pad.drawFeedback(s, time: 0.12 + Double(i) * 0.19, reduced: false)
            let im = r.snapshot(
                atTime: 0, with: CGSize(width: 780, height: 680), antialiasingMode: .multisampling4X)
            let rep = NSBitmapImageRep(data: im.tiffRepresentation!)!
            try rep.representation(using: .jpeg, properties: [.compressionFactor: 0.95])!.write(
                to: URL(fileURLWithPath: "/tmp/pad-wave-\(i).jpg"))
        }
    }
}
#endif
