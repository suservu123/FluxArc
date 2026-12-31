#if !os(tvOS)
import CoreGraphics
import SceneKit
import simd

// MARK: - PadTouchTrail
// Particle trail of fingers on the touchpad.
@MainActor final class PadTouchTrail {
    private struct Spark { let node: SCNNode; var speed = SIMD3<Float>() }
    private static let inks: [[SIMD3<Double>]] = [
        [SIMD3(0.55, 0.97, 1), SIMD3(0.1, 0.72, 1), SIMD3(0.16, 0.36, 1), SIMD3(0.38, 0.2, 1)],
        [SIMD3(0.7, 1, 0.95), SIMD3(0.15, 0.95, 0.85), SIMD3(0.05, 0.65, 0.95), SIMD3(0.1, 0.35, 1)],
    ]
    private static let shades = 12

    private let palettes = PadTouchTrail.inks.map { ink in
        (0..<PadTouchTrail.shades).map { PadTouchTrail.glow(PadTouchTrail.blend(ink, at: Double($0) / Double(PadTouchTrail.shades - 1)), size: 0.15) }
    }
    private var dots: [(node: SCNNode, finger: Int)] = []
    private var sparks: [Spark] = []
    private var tips: [SCNNode] = []
    private var last: [SIMD3<Float>?] = [nil, nil]
    private var nextDot = 0
    private var nextSpark = 0
    private var beat: Float = 0

    var isVisible: Bool { dots.contains { $0.node.opacity > 0 } || sparks.contains { $0.node.opacity > 0 } }

    init(parent: SCNNode) {
        for _ in 0..<240 { dots.append((Self.node(palettes[0][0], in: parent), 0)) }
        let star = Self.glow(SIMD3(0.8, 0.97, 1), size: 0.05)
        for _ in 0..<36 { sparks.append(Spark(node: Self.node(star, in: parent))) }
        for ink in Self.inks { tips.append(Self.node(Self.glow(ink[0], size: 0.34), in: parent)) }
    }

    func draw(_ points: [SIMD3<Float>?]) {
        for (node, finger) in dots where node.opacity > 0 {
            let left = max(node.opacity - 0.016, 0)
            node.opacity = left
            node.simdScale = SIMD3(repeating: 0.25 + 0.75 * Float(left))
            node.geometry = palettes[finger][Int((1 - left) * CGFloat(Self.shades - 1))]
        }
        for spark in sparks where spark.node.opacity > 0 {
            spark.node.simdPosition += spark.speed
            spark.node.opacity = max(spark.node.opacity - 0.026, 0)
        }
        beat += 0.13
        for (i, point) in points.prefix(last.count).enumerated() {
            tips[i].opacity = point == nil ? 0 : 1
            defer { last[i] = point }
            guard let point else { continue }
            tips[i].simdPosition = point
            tips[i].simdScale = SIMD3(repeating: 1 + 0.14 * sin(beat))
            line(from: last[i] ?? point, to: point, finger: i)
        }
    }

    private func line(from: SIMD3<Float>, to: SIMD3<Float>, finger: Int) {
        let steps = max(Int(simd_distance(from, to) / 0.014), 1)
        for step in 1...steps {
            dots[nextDot].finger = finger
            let node = dots[nextDot].node
            node.simdPosition = simd_mix(from, to, SIMD3(repeating: Float(step) / Float(steps)))
            node.opacity = 1
            nextDot = (nextDot + 1) % dots.count
        }
        guard simd_distance(from, to) > 0.004 else { return }
        let angle = Float(nextSpark) * 2.4
        sparks[nextSpark].node.simdPosition = to
        sparks[nextSpark].node.opacity = 1
        sparks[nextSpark].speed = SIMD3(cos(angle), sin(angle), 0.35) * (0.0025 + 0.0015 * Float(nextSpark % 3))
        nextSpark = (nextSpark + 1) % sparks.count
    }

    private static func node(_ geometry: SCNGeometry, in parent: SCNNode) -> SCNNode {
        let node = SCNNode(geometry: geometry)
        node.opacity = 0
        node.renderingOrder = 30
        parent.addChildNode(node)
        return node
    }

    private static func blend(_ ink: [SIMD3<Double>], at place: Double) -> SIMD3<Double> {
        let x = place * Double(ink.count - 1), i = min(Int(x), ink.count - 2)
        return simd_mix(ink[i], ink[i + 1], SIMD3(repeating: x - Double(i)))
    }

    private static func glow(_ ink: SIMD3<Double>, size: CGFloat) -> SCNGeometry {
        let plane = SCNPlane(width: size, height: size)
        guard let material = plane.firstMaterial else { return plane }
        material.lightingModel = .constant
        material.diffuse.contents = picture(ink)
        material.blendMode = .add
        material.writesToDepthBuffer = false
        material.readsFromDepthBuffer = false
        return plane
    }

    private static func picture(_ ink: SIMD3<Double>) -> CGImage? {
        let side = 64, space = CGColorSpace(name: CGColorSpace.sRGB)!
        let alpha = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let context = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: alpha)
        else { return nil }
        let stops: [(place: CGFloat, light: Double)] = [(0, 0.85), (0.16, 0.6), (0.36, 0.13), (1, 0)]
        let colors = stops.map {
            CGColor(colorSpace: space, components: [ink.x * $0.light, ink.y * $0.light, ink.z * $0.light, 1].map { CGFloat($0) })!
        }
        guard let fade = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: stops.map(\.place)) else { return nil }
        let middle = CGPoint(x: side / 2, y: side / 2)
        context.drawRadialGradient(
            fade, startCenter: middle, startRadius: 0, endCenter: middle, endRadius: CGFloat(side) / 2,
            options: .drawsAfterEndLocation)
        return context.makeImage()
    }
}
// End: PadTouchTrail
#endif
