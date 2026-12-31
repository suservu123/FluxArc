#if !os(tvOS)
import GameController
import SceneKit
import SwiftUI
import simd

#if os(macOS)

// MARK: - PlatformColor
// AppKit and UIKit type aliases.
private typealias PlatformColor = NSColor
private typealias PlatformPath = NSBezierPath
#else
private typealias PlatformColor = UIColor
private typealias PlatformPath = UIBezierPath
// End: PlatformColor
#endif

// MARK: - PadAttitude
// Orientation from the gyroscope.
public struct PadAttitude {
    public private(set) var q = simd_quatd(ix: 0, iy: 0, iz: 0, r: 1)
    public init() {}

    public mutating func update(gyro: SIMD3<Double>, accel: SIMD3<Double>, dt: Double) {
        let rate = simd_length(gyro)
        if rate > 1e-4 { q = q * simd_quatd(angle: rate * dt, axis: gyro / rate) }
        let g = simd_length(accel)
        if g > 0.85, g < 1.15 {
            let axis = simd_cross(accel / g, q.inverse.act(SIMD3(0, 0, -1)))
            let sine = simd_length(axis)
            if sine > 1e-4 {
                q = q * simd_quatd(angle: asin(min(sine, 1)) * min(dt * 2, 1), axis: axis / sine)
            }
        }
        q = q.normalized
    }

    public mutating func reset() { self = PadAttitude() }
}
// End: PadAttitude

// MARK: - PadPose
// Position and rotation of the model. Links: PadRawReader.swift.
struct PadPose: Equatable {
    var stops = PadRawState()
    var angle = 0
    var left = SIMD2<Float>(), right = SIMD2<Float>()
    var l2: Float = 0, r2: Float = 0
    var light = SIMD3<Float>(0, 0, 0)
    var player = -1
    var pressed: Set<String> = []
    var fingers: [SIMD2<Float>?] = [nil, nil]
    var muted = false
    var shake = SIMD2<Float>()
}
// End: PadPose

// MARK: - PadScene
// 3D scene of the controller: loading, buttons, lights and animation. Links: PadWaves.swift,
// PadTriggerBuzz.swift, PadTouchTrail.swift.
@MainActor
final class PadScene {
    static let buttonNames = [
        "a", "b", "x", "y", "up", "down", "left", "right", "l1", "r1", "menu", "options", "home",
        "touch", "l3", "r3",
    ]

    let scene = SCNScene()
    let camera = SCNNode()
    private let pad = SCNNode()
    private let model = SCNNode()
    private var parts: [String: (pivot: SCNNode, rest: SIMD3<Float>)] = [:]
    private lazy var trail = PadTouchTrail(parent: pad)
    private let lightbar = SCNMaterial()
    private var playerDots: [SCNNode] = []
    private var muteLamp = SCNNode()
    private var sticks = (SIMD2<Float>(), SIMD2<Float>())
    private var pulls = SIMD2<Float>()
    #if os(macOS)
    private var waves: PadWaves?
    private var buzzers: [PadTriggerBuzz] = []
    func drawFeedback(_ signal: PadSignal, time: Double, reduced: Bool) {
        if waves == nil && signal.active { waves = PadWaves(parent: model) }
        waves?.draw(signal, time: time, reduced: reduced)
        let kicks = drawn?.pose.shake ?? .zero
        if buzzers.isEmpty && kicks.max() > 0 {
            buzzers = [CGFloat(12), -12].map {
                PadTriggerBuzz(at: SCNVector3($0, 13.4, 3.4), in: model, facingBack: true, size: 0.27)
            }
        }
        for (i, buzz) in buzzers.enumerated() where i < 2 {
            buzz.draw(kicks[i] > 0 ? 1 : 0, time: time, reduced: reduced)
        }
    }
    #endif
    private var drawn: (q: simd_quatd, pose: PadPose)?
    private(set) var redraws = 0
    private var surface: [SIMD3<Float>] = []
    private static let scale: Float = 0.082

    private static let blue = PlatformColor(red: 0.1, green: 0.5, blue: 1, alpha: 1)

    private let isEdge: Bool
    private var stopCaps: [String: SCNNode] = [:]

    // MARK: - Setup
    // Builds the scene.
    init(isEdge: Bool = false) {
        self.isEdge = isEdge
        let world = SCNNode()
        world.simdEulerAngles = SIMD3(-.pi / 2, 0, 0)
        scene.rootNode.addChildNode(world)
        world.addChildNode(pad)
        load()
        light()
    }
    // End: Setup

    // MARK: - Live state
    // Shows presses, sticks, rumble and lights on the model.
    func apply(_ q: simd_quatd, _ pose: PadPose) {
        let eased = simd_length(pose.left - sticks.0) + simd_length(pose.right - sticks.1)
            + simd_length(SIMD2(pose.l2, pose.r2) - pulls)
        if let drawn, drawn.pose == pose, eased < 0.004, !trail.isVisible,
            abs(simd_dot(drawn.q.vector, q.vector)) > 0.999999
        {
            return
        }
        drawn = (q, pose)
        redraws += 1
        pad.simdOrientation = simd_quatf(
            ix: Float(q.imag.x), iy: Float(q.imag.y), iz: Float(q.imag.z), r: Float(q.real))
        #if os(macOS)
        if isEdge {
            switch pose.angle {
            case 1: turn(0, 0.37)
            case 2: fnAngle(1.12, -1.04)
            case 3: turn(.pi, 0.37)
            default: break
            }
            let field: CGFloat = pose.angle == 2 ? 12 : 27
            if camera.camera?.fieldOfView != field { camera.camera?.fieldOfView = field }
            for (name, down) in [("Fn-L", pose.stops.leftFn), ("Fn-R", pose.stops.rightFn)] {
                if let key = scene.rootNode.childNode(withName: name, recursively: true) {
                    tint(key, down ? 1 : 0)
                }
            }
            stopCaps["stop-L"]?.simdPosition.y = Float(1 - min(2, pose.stops.leftStop)) * 0.94
            stopCaps["stop-R"]?.simdPosition.y = Float(1 - min(2, pose.stops.rightStop)) * 0.94
        }
        #endif
        for name in Self.buttonNames {
            guard let part = parts[name] else { continue }
            let down = pose.pressed.contains(name)
            let travel: Float = name == "menu" || name == "options" ? 0.05 : 0.15
            part.pivot.simdPosition = part.rest + SIMD3(0, 0, down ? travel : 0)
            tint(part.pivot, down ? 1 : 0)
        }
        sticks.0 += (pose.left - sticks.0) * 0.4
        sticks.1 += (pose.right - sticks.1) * 0.4
        pulls += (SIMD2(pose.l2, pose.r2) - pulls) * 0.4
        muteLamp.isHidden = !pose.muted
        for (name, tilt) in [("l3", sticks.0), ("r3", sticks.1)] {
            parts[name]?.pivot.simdEulerAngles = SIMD3(tilt.y * 0.3, tilt.x * 0.3, 0)
        }
        let kicked = pulls - pose.shake * 1.8
        for (name, pull) in [("l2", kicked.x), ("r2", kicked.y)] {
            guard let part = parts[name] else { continue }
            part.pivot.simdEulerAngles.x = pull * 0.28
            tint(part.pivot, CGFloat(pull))
        }
        trail.draw(pose.fingers.map { $0.map(onTouchpad) })
        lightbar.diffuse.contents = PlatformColor(
            red: CGFloat(pose.light.x), green: CGFloat(pose.light.y), blue: CGFloat(pose.light.z),
            alpha: 1)
        let lit = Self.playerDots(pose.player)
        for (i, dot) in playerDots.enumerated() { dot.opacity = lit.contains(i) ? 1 : 0.12 }
    }

    private func tint(_ node: SCNNode, _ amount: CGFloat) {
        node.enumerateHierarchy { child, _ in
            guard let m = child.geometry?.firstMaterial, m.lightingModel != .constant else { return }
            if child.geometry?.name == "cap" {
                m.multiply.contents = amount > 0 ? Self.blue : PlatformColor.white
                return
            }
            m.multiply.contents = amount >= 1 ? Self.blue : PlatformColor.white
            m.emission.contents = amount > 0 ? Self.blue : PlatformColor.black
            m.emission.intensity = amount * 0.8
        }
    }

    nonisolated static func shake(pull: Float, from: Float, time: Double) -> Float {
        pull >= from && (time * 10).truncatingRemainder(dividingBy: 1) < 0.5 ? 0.35 : 0
    }

    nonisolated static func playerDots(_ player: Int) -> Set<Int> {
        switch player {
        case 0: [2]
        case 1: [1, 3]
        case 2: [0, 2, 4]
        case 3: [0, 1, 3, 4]
        default: []
        }
    }

    private func stud(_ x: Float, _ y: Float, radius: CGFloat, _ material: SCNMaterial) -> SCNNode {
        let z = surface.reduce(Float(0)) { low, p in
            abs(p.x - x) < 0.15 && abs(p.y - y) < 0.3 ? min(low, p.z) : low
        }
        let sphere = SCNSphere(radius: radius)
        sphere.materials = [material]
        let node = SCNNode(geometry: sphere)
        node.simdPosition = SIMD3(x, y, z)
        return node
    }
    // End: Live state

    // MARK: - Model loading
    // Lights, parts, materials and caps.
    private func buildLights() {
        lightbar.lightingModel = .constant
        var studs: [SCNNode] = []
        for side: Float in [-1, 1] {
            for i in 0..<60 {
                let t = Float(i) / 59
                studs.append(stud(side * (7.0 + 1.15 * t), 5.2 + 6.6 * t, radius: 0.12, lightbar))
            }
        }
        for i in -2...2 {
            let white = Self.paint(1)
            playerDots.append(stud(Float(i) * 0.75, 3.5, radius: 0.18, white))
        }
        let orange = SCNMaterial()
        orange.lightingModel = .constant
        orange.diffuse.contents = PlatformColor.orange
        muteLamp = stud(0, -2.1, radius: 0.22, orange)
        muteLamp.simdScale = SIMD3(3.4, 1, 1)
        muteLamp.isHidden = true
        (studs + playerDots + [muteLamp]).forEach(model.addChildNode)
        surface = []
    }

    nonisolated static func part(_ c: SIMD3<Float>, _ s: SIMD3<Float>) -> String? {
        let face = c.z < -3.5
        func near(_ x: Float, _ y: Float, _ r: Float) -> Bool {
            abs(c.x - x) < r && abs(c.y - y) < r && max(s.x, s.y) < 6
        }
        for (name, x) in [("l3", Float(6.2)), ("r3", -6.2)] where c.z < -5.3 && near(x, 0, 2) {
            return name
        }
        for (name, x, y) in [
            ("y", Float(-12.2), Float(8.3)), ("a", -12.2, 2.5), ("x", -9.3, 5.4), ("b", -15.1, 5.4),
            ("up", 12.1, 7.4), ("down", 12.3, 3.5), ("right", 10.3, 5.4), ("left", 14.1, 5.5),
        ] where face && near(x, y, 1.3) {
            return name
        }
        for (name, x) in [("options", Float(9.1)), ("menu", -9.1)] where face && near(x, 9.7, 1) {
            return name
        }
        if face, near(0, 0.2, 1.7), max(s.x, s.y) < 3 { return "home" }
        if face, abs(c.x) < 1, c.y > 6, c.y < 11, s.x > 10 { return "touch" }
        for (side, x) in [("l", Float(12)), ("r", -12)] where abs(c.x - x) < 1 && c.y > 9 {
            return side + (c.z > 0 ? "2" : "1")
        }
        return nil
    }

    private func load() {
        model.simdEulerAngles = SIMD3(0, .pi, 0)
        model.simdScale = SIMD3(repeating: Self.scale)
        pad.addChildNode(model)
        guard
            let url = Bundle.module.url(
                forResource: "DualSense", withExtension: "usdz", subdirectory: "Models"),
            let file = try? SCNScene(url: url, options: nil)
        else { return }
        var meshes: [SCNNode] = []
        file.rootNode.enumerateHierarchy { node, _ in if node.geometry != nil { meshes.append(node) }
        }
        for mesh in meshes { split(mesh, transform: mesh.simdWorldTransform) }
        #if os(macOS)
        if isEdge {
            edge()
            buildLights()
            return
        }
        #endif
        buildButtons()
        buildLights()
        for (name, x) in [("l3", Float(6.2)), ("r3", -6.2)] {
            let ball = SCNSphere(radius: 3.1)
            ball.materials = [Self.paint(0.05)]
            let socket = SCNNode(geometry: ball)
            socket.simdPosition = SIMD3(x, 0, -2.1)
            model.addChildNode(socket)
            let rod = SCNCylinder(radius: 1.3, height: 2.6)
            rod.materials = [Self.paint(0.07)]
            let shaft = SCNNode(geometry: rod)
            shaft.simdPosition.z = -1.8
            shaft.simdEulerAngles.x = .pi / 2
            parts[name]?.pivot.addChildNode(shaft)
        }
    }

    private static func paint(_ white: CGFloat) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = PlatformColor(white: white, alpha: 1)
        m.isDoubleSided = true
        return m
    }

    private static func gloss(_ white: CGFloat) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = PlatformColor(white: white, alpha: 1)
        m.roughness.contents = 0.12
        m.metalness.contents = 0.0
        m.emission.contents = PlatformColor.black
        return m
    }

    private static func cap(_ path: PlatformPath, depth: CGFloat) -> SCNShape {
        path.flatness = 0.02
        let shape = SCNShape(path: path, extrusionDepth: depth)
        shape.chamferRadius = 0.32
        shape.materials = [gloss(0.8)]
        shape.name = "cap"
        return shape
    }

    private static func polygon(_ points: [CGPoint]) -> PlatformPath {
        let path = PlatformPath()
        path.move(to: points[0])
        for point in points.dropFirst() {
            #if os(macOS)
            path.line(to: point)
            #else
            path.addLine(to: point)
            #endif
        }
        path.close()
        return path
    }
    // End: Model loading

    // MARK: - Cutting buttons
    // Splits the mesh into buttons that can move.
    private func buildButtons() {
        for (name, x, y, sink) in [
            ("a", Float(-12.2), Float(2.5), Float(0.25)), ("b", -15.1, 5.4, 0.5),
            ("x", -9.3, 5.4, 0.1), ("y", -12.2, 8.3, 0.25),
        ] {
            guard let holder = parts[name]?.pivot else { continue }
            holder.childNodes.forEach { $0.removeFromParentNode() }
            let round = PlatformPath(ovalIn: CGRect(x: -1.28, y: -1.28, width: 2.56, height: 2.56))
            let top = SCNNode(geometry: Self.cap(round, depth: 1.25))
            top.simdPosition = SIMD3(x, y, -5.825 + sink)
            holder.addChildNode(top)
            let socket = SCNTorus(ringRadius: 1.34, pipeRadius: 0.09)
            socket.materials = [Self.paint(0.45)]
            let ring = SCNNode(geometry: socket)
            ring.simdPosition = SIMD3(x, y, -5.75 + sink)
            ring.simdEulerAngles.x = .pi / 2
            model.addChildNode(ring)

            func stroke(_ from: SIMD2<Float>, _ to: SIMD2<Float>) {
                let d = to - from
                let bar = SCNBox(
                    width: CGFloat(simd_length(d) + 0.17), height: 0.17, length: 0.05,
                    chamferRadius: 0.02)
                bar.materials = [Self.paint(0.32)]
                let node = SCNNode(geometry: bar)
                node.simdPosition = SIMD3(x + (from.x + to.x) / 2, y + (from.y + to.y) / 2, -6.48 + sink)
                node.simdEulerAngles.z = atan2(d.y, d.x)
                holder.addChildNode(node)
            }
            func loop(_ points: [SIMD2<Float>]) {
                for (i, point) in points.enumerated() { stroke(point, points[(i + 1) % points.count]) }
            }
            switch name {
            case "a":
                stroke(SIMD2(-0.52, -0.52), SIMD2(0.52, 0.52))
                stroke(SIMD2(-0.52, 0.52), SIMD2(0.52, -0.52))
            case "x":
                loop([SIMD2(-0.52, -0.52), SIMD2(0.52, -0.52), SIMD2(0.52, 0.52), SIMD2(-0.52, 0.52)])
            case "y": loop([SIMD2(0, 0.66), SIMD2(-0.62, -0.42), SIMD2(0.62, -0.42)])
            default:
                loop(
                    (0..<24).map {
                        let a = Float($0) / 24 * 2 * .pi
                        return SIMD2(cos(a), sin(a)) * 0.6
                    })
            }
        }
        for (name, turn) in [("up", Float(0)), ("down", .pi), ("right", .pi / 2), ("left", -.pi / 2)] {
            guard let holder = parts[name]?.pivot else { continue }
            holder.childNodes.forEach { $0.removeFromParentNode() }
            let arm = SCNNode()
            arm.simdPosition = SIMD3(12.2, 5.45, -5.9)
            arm.simdEulerAngles.z = turn
            holder.addChildNode(arm)
            let top = SCNNode(
                geometry: Self.cap(
                    Self.polygon([
                        CGPoint(x: -1.05, y: 3.25), CGPoint(x: 1.05, y: 3.25), CGPoint(x: 1.05, y: 1.75),
                        CGPoint(x: 0, y: 0.6), CGPoint(x: -1.05, y: 1.75),
                    ]), depth: 1.4))
            arm.addChildNode(top)
            let tip = SCNShape(
                path: Self.polygon([
                    CGPoint(x: -0.34, y: 2.35), CGPoint(x: 0.34, y: 2.35), CGPoint(x: 0, y: 2.82),
                ]), extrusionDepth: 0.05)
            tip.materials = [Self.paint(0.45)]
            let mark = SCNNode(geometry: tip)
            mark.simdPosition.z = -0.71
            arm.addChildNode(mark)
        }
    }

    private func split(_ mesh: SCNNode, transform: simd_float4x4) {
        guard let geometry = mesh.geometry, let source = geometry.sources(for: .vertex).first
        else { return }
        var points: [SIMD3<Float>] = []
        points.reserveCapacity(source.vectorCount)
        source.data.withUnsafeBytes { raw in
            for i in 0..<source.vectorCount {
                let o = source.dataOffset + i * source.dataStride
                let v = SIMD4(
                    raw.loadUnaligned(fromByteOffset: o, as: Float.self),
                    raw.loadUnaligned(fromByteOffset: o + 4, as: Float.self),
                    raw.loadUnaligned(fromByteOffset: o + 8, as: Float.self), 1)
                let w = transform * v
                points.append(SIMD3(w.x, w.y, w.z))
            }
        }
        surface += points
        var ids: [SIMD3<Int32>: Int] = [:]
        let weld = points.map { p -> Int in
            let key = SIMD3<Int32>((p * 500).rounded(.toNearestOrEven))
            if let id = ids[key] { return id }
            ids[key] = ids.count
            return ids.count - 1
        }
        var parent = Array(0..<ids.count)
        func find(_ a: Int) -> Int {
            var a = a
            while parent[a] != a {
                parent[a] = parent[parent[a]]
                a = parent[a]
            }
            return a
        }
        var triangles: [SIMD3<UInt32>] = []
        for element in geometry.elements where element.primitiveType == .triangles {
            let width = element.bytesPerIndex
            element.data.withUnsafeBytes { raw in
                func index(_ i: Int) -> UInt32 {
                    switch width {
                    case 4: raw.loadUnaligned(fromByteOffset: i * 4, as: UInt32.self)
                    case 2: UInt32(raw.loadUnaligned(fromByteOffset: i * 2, as: UInt16.self))
                    default: UInt32(raw[i])
                    }
                }
                for t in 0..<element.primitiveCount {
                    let v = SIMD3(index(t * 3), index(t * 3 + 1), index(t * 3 + 2))
                    triangles.append(v)
                    for k in 1...2 {
                        let a = find(weld[Int(v.x)])
                        let b = find(weld[Int(v[k])])
                        if a != b { parent[a] = b }
                    }
                }
            }
        }
        var low: [Int: SIMD3<Float>] = [:]
        var high: [Int: SIMD3<Float>] = [:]
        let roots = triangles.map { find(weld[Int($0.x)]) }
        for (v, root) in zip(triangles, roots) {
            for k in 0..<3 {
                let p = points[Int(v[k])]
                low[root] = simd_min(low[root] ?? p, p)
                high[root] = simd_max(high[root] ?? p, p)
            }
        }
        let names = Dictionary(
            uniqueKeysWithValues: low.map { root, a -> (Int, String) in
                let b = high[root]!
                let name = Self.part((a + b) / 2, b - a) ?? ""
                let top: [String: Float] = [
                    "a": -6.1, "b": -6.1, "x": -6.3, "y": -6.2, "up": -6.25, "down": -6.25, "left": -6.25,
                    "right": -6.25,
                ]
                if isEdge, let z = top[name], a.z < z { return (root, name + "Glass") }
                return (root, (name == "l3" || name == "r3") && b.z - a.z < 1 ? "collar" : name)
            })
        var sorted: [String: [UInt32]] = [:]
        for (v, root) in zip(triangles, roots) {
            sorted[names[root]!, default: []].append(contentsOf: [v.x, v.y, v.z])
        }
        for (key, indices) in sorted {
            let glass = key.hasSuffix("Glass")
            let name = glass ? String(key.dropLast(5)) : key

            let piece = SCNGeometry(
                sources: geometry.sources,
                elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
            piece.materials = geometry.materials.map { $0.copy() as! SCNMaterial }
            if !name.isEmpty { for m in piece.materials { m.transparent.contents = nil } }
            if isEdge && !name.isEmpty {
                for m in piece.materials {
                    m.transparent.contents = PlatformColor.white
                    m.transparencyMode = .aOne
                    m.isDoubleSided = true
                }
                if glass {
                    let m = SCNMaterial()
                    m.lightingModel = .blinn
                    m.diffuse.contents = PlatformColor(red: 0.28, green: 0.34, blue: 0.43, alpha: 1)
                    m.specular.contents = PlatformColor.white
                    m.shininess = 0.36
                    m.writesToDepthBuffer = false
                    m.transparencyMode = .singleLayer
                    m.transparency = 0.95
                    m.shaderModifiers = [
                        .fragment: """
                        #pragma transparent
                        #pragma body
                        float rim = pow(1.0 - saturate(dot(_surface.normal, _surface.view)), 2.2);
                        float glint = smoothstep(0.1,0.95,_output.color.r);
                        _output.color.a = 0.19 + 0.63*rim + 0.14*glint;
                        _output.color.rgb += 0.18*rim;
                        """
                    ]
                    piece.materials = [m]
                }
            }
            if name == "collar" { piece.materials = [Self.paint(0.07)] }
            #if os(macOS)
            if isEdge && name.isEmpty { for m in piece.materials { rearFinish(m, transform) } }
            #endif
            let node = SCNNode(geometry: piece)
            if glass { node.renderingOrder = 10 }
            let fixed = name.isEmpty || name == "collar"
            let pivot = fixed ? SIMD3<Float>() : Self.pivot(name)
            var moved = transform
            moved.columns.3 -= SIMD4(pivot, 0)
            node.simdTransform = moved
            if fixed {
                model.addChildNode(node)
                continue
            }
            let holder = parts[name]?.pivot ?? SCNNode()
            holder.simdPosition = pivot
            holder.addChildNode(node)
            model.addChildNode(holder)
            parts[name] = (holder, pivot)
        }
    }

    private static func pivot(_ name: String) -> SIMD3<Float> {
        switch name {
        case "l3": SIMD3(6.2, 0, -3)
        case "r3": SIMD3(-6.2, 0, -3)
        case "l2": SIMD3(12, 12.4, 1)
        case "r2": SIMD3(-12, 12.4, 1)
        default: SIMD3()
        }
    }

    var partNames: Set<String> { Set(parts.keys) }

    private func onTouchpad(_ finger: SIMD2<Float>) -> SIMD3<Float> {
        let x = finger.x * 0.55
        let y = 0.68 + finger.y * 0.27
        let hit = parts["touch"].flatMap { part in
            part.pivot.hitTestWithSegment(
                from: part.pivot.convertPosition(SCNVector3(x, y, 2), from: pad),
                to: part.pivot.convertPosition(SCNVector3(x, y, -1), from: pad), options: nil
            ).first
        }
        let z = hit.map { Float(pad.convertPosition($0.worldCoordinates, from: nil).z) } ?? 0.5
        return SIMD3(x, y, z + 0.025)
    }

    private func light() {
        let lens = SCNCamera()
        lens.fieldOfView = 27
        camera.camera = lens
        let (distance, elevation) = (Float(8.6), Float(1.2))
        camera.simdPosition = SIMD3(0, distance * sin(elevation) - 0.1, distance * cos(elevation))
        camera.simdEulerAngles = SIMD3(-elevation, 0, 0)
        scene.rootNode.addChildNode(camera)
        for (type, intensity, angles) in [
            (SCNLight.LightType.ambient, CGFloat(260), SIMD3<Float>(0, 0, 0)),
            (.directional, 560, SIMD3(-1.0, -0.6, 0)),
            (.directional, 240, SIMD3(-0.4, 0.9, 0)),
            (.directional, 340, SIMD3(0.7, 0.2, 0)),
        ] {
            let node = SCNNode()
            node.light = SCNLight()
            node.light?.type = type
            node.light?.intensity = intensity
            node.simdEulerAngles = angles
            scene.rootNode.addChildNode(node)
        }
    }
    // End: Cutting buttons
}

#if os(macOS)
extension PadScene {
    fileprivate func fnAngle(_ yaw: Float, _ pitch: Float) {
        pad.simdOrientation =
            simd_quatf(angle: pitch, axis: SIMD3(1, 0, 0))
            * simd_quatf(angle: yaw, axis: SIMD3(0, 0, 1))
    }
    fileprivate func turn(_ yaw: Float, _ pitch: Float) {
        pad.simdOrientation =
            simd_quatf(angle: pitch, axis: SIMD3(1, 0, 0))
            * simd_quatf(angle: yaw, axis: SIMD3(0, 1, 0))
    }
}
extension PadScene {
    fileprivate func edge() {
        for name in ["touch", "a", "b", "x", "y", "up", "down", "left", "right"] {
            parts[name]?.pivot.enumerateHierarchy { n, _ in
                guard let m = n.geometry?.firstMaterial, n.renderingOrder != 10 else { return }
                m.shaderModifiers = [
                    .fragment: """
                    #pragma body
                    float lum=dot(_output.color.rgb,float3(0.2126,0.7152,0.0722));
                    float base=dot(_surface.diffuse.rgb,float3(0.2126,0.7152,0.0722));
                    float ink=1.0-smoothstep(0.26,0.54,base);
                    _output.color.rgb=mix(float3(0.020,0.025,0.036)+0.022*lum,float3(0.89,0.92,0.97),ink);
                    _output.color.a=1.0;
                    """
                ]
                if name == "touch" {
                    let t = n.simdConvertTransform(matrix_identity_float4x4, to: self.model)
                    func col(_ v: SIMD4<Float>) -> String { "float4(\(v.x),\(v.y),\(v.z),\(v.w))" }
                    m.shaderModifiers = [
                        .fragment: """
                        #pragma body
                        float4x4 basis=float4x4(\(col(t.columns.0)),\(col(t.columns.1)),\(col(t.columns.2)),\(col(t.columns.3)));
                        float3 pt=(basis*scn_node.inverseModelViewTransform*float4(_surface.position,1.0)).xyz;
                        float2 grid=float2(-pt.x,pt.y)*1.94;
                        float2 tile=floor(grid);
                        float2 uv=fract(grid)-0.5;
                        float kind=fract((tile.x+tile.y)*0.25)*4.0;
                        float dist;
                        if(kind<0.5) dist=abs(max(abs(uv.x)*0.866+uv.y*0.5,-uv.y)-0.144);
                        else if(kind<1.5) dist=abs(length(uv)-0.216);
                        else if(kind<2.5) dist=max(abs(abs(uv.x)-abs(uv.y))*0.707,max(abs(uv.x),abs(uv.y))-0.19);
                        else dist=abs(max(abs(uv.x),abs(uv.y))-0.19);
                        float aa=clamp(0.55*length(fwidth(grid)),0.008,0.16);
                        float mark=1.0-smoothstep(0.045-aa,0.045+aa,dist);
                        float glint=clamp((dfdy(dist)-dfdx(dist))*5.0,-1.0,1.0);
                        float3 graphite=_output.color.rgb*float3(0.033,0.036,0.041);
                        _output.color.rgb=max(float3(0.002),graphite+smoothstep(0.004,0.016,graphite.g)*mark*(0.027+0.042*glint));
                        """
                    ]
                }
            }
        }
        func block(
            _ pos: SIMD3<Float>, _ w: CGFloat, _ h: CGFloat, _ depth: CGFloat, _ color: CGFloat,
            _ angle: Float = 0
        ) {
            let g = SCNBox(width: w, height: h, length: depth, chamferRadius: min(0.36, depth * 0.45))
            let mat = SCNMaterial()
            mat.lightingModel = .blinn
            mat.diffuse.contents = NSColor(white: color, alpha: 1)
            mat.specular.contents = NSColor(white: 0.64, alpha: 1)
            g.materials = [mat]
            let n = SCNNode(geometry: g)
            n.simdPosition = pos
            n.simdEulerAngles.z = angle
            model.addChildNode(n)
        }
        for side: Float in [-1, 1] {
            functionKey(side)
        }
        func text(
            _ str: String, _ x: Float, _ y: Float, _ z: Float, _ size: Float, _ tilt: Float = 0
        ) {
            let g = SCNText(string: str, extrusionDepth: 0.01)
            g.font = NSFont.systemFont(ofSize: 12, weight: .semibold)
            g.flatness = 0.05
            g.materials = [Self.paint(0.76)]
            let n = SCNNode(geometry: g)
            let (a, b) = n.boundingBox
            n.pivot = SCNMatrix4MakeTranslation((a.x + b.x) / 2, (a.y + b.y) / 2, 0)
            n.simdScale = SIMD3(repeating: size / 12)
            n.simdPosition = SIMD3(x, y, z)
            n.simdEulerAngles.x = tilt
            model.addChildNode(n)
        }
        text("DualSense Edge™ Wireless Controller", 0, 3.27, 1.835, 0.35)
        text("SONY", 0, 1.30, 1.842, 0.85)
        text("MODEL   CFI-ZCP1     /     WIRELESS", 0, 2.64, 1.84, 0.27)
        text("DUALSENSE   •   EDGE", 0, 2.18, 1.84, 0.23)
        text("RELEASE", 0, -1.4, 1.55, 0.28, 0.28)
        block(SIMD3(0, 0.65, 1.78), 2.05, 0.17, 0.14, 0.04)
        block(SIMD3(0, -0.42, 1.67), 1.98, 0.48, 0.24, 0.04)
        block(SIMD3(0, -0.42, 1.78), 1.16, 0.31, 0.18, 0.21)
        for side: Float in [-1, 1] {
            text(side > 0 ? "LB" : "RB", 5.42 * side, 0.34, 1.8, 0.43)
            triggerStop(side)
            block(SIMD3(side * 5.85, 1.85, 1.83), 1.90, 2.06, 0.84, 0.04)
            block(SIMD3(side * 5.85, 1.85, 2.38), 1.31, 1.29, 1.45, 0.11)
            let path = NSBezierPath()
            path.move(to: CGPoint(x: 5.6, y: 2.51))
            func curve(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ x: Double, _ y: Double) {
                path.curve(
                    to: CGPoint(x: x, y: y), controlPoint1: CGPoint(x: a, y: b),
                    controlPoint2: CGPoint(x: c, y: d))
            }
            curve(7.4, 2.53, 9.47, 2.02, 10.13, 0.84)
            curve(10.65, 0.0, 11.24, -1.64, 10.49, -2.04)
            curve(9.65, -2.48, 9.04, -1.42, 8.48, -0.56)
            curve(7.80, 0.57, 7.18, 0.98, 5.57, 1.06)
            curve(4.96, 1.11, 4.93, 2.48, 5.6, 2.51)
            path.close()
            path.flatness = 0.018
            let g = SCNShape(path: path, extrusionDepth: 0.30)
            g.chamferRadius = 0.12
            let mat = SCNMaterial()
            mat.lightingModel = .blinn
            mat.diffuse.contents = NSColor(white: 0.12, alpha: 1)
            mat.specular.contents = NSColor(white: 0.52, alpha: 1)
            mat.shininess = 0.64
            mat.isDoubleSided = true
            mat.shaderModifiers = [
                .geometry:
                    "_geometry.position.z += 0.056*pow(max(0.0,_geometry.position.x-5.15),2.0); _geometry.normal.x -= _geometry.normal.z*0.112*max(0.0,_geometry.position.x-5.15);"
            ]
            g.materials = [mat]
            let n = SCNNode(geometry: g)
            n.simdScale.x = side
            n.simdPosition.z = 3
            model.addChildNode(n)
        }
    }

    fileprivate func rearFinish(_ m: SCNMaterial, _ t: simd_float4x4) {
        func col(_ a: SIMD4<Float>) -> String { "float4(\(a.x),\(a.y),\(a.z),\(a.w))" }
        m.shaderModifiers = [
            .fragment: """
            #pragma body
            float4x4 base=float4x4(\(col(t.columns.0)),\(col(t.columns.1)),\(col(t.columns.2)),\(col(t.columns.3)));
            float3 p=(base*scn_node.inverseModelViewTransform*float4(_surface.position,1.0)).xyz;
            float x=abs(p.x),y=p.y;
            if(p.z>1.1 && y>5.5 && y<10.6 && x>5.5 && x<8.7) {
                float2 uv=float2(x-7.73,y-7.51);
                uv=float2(0.99789*uv.x-0.06495*uv.y,0.06495*uv.x+0.99789*uv.y);
                float d=length(float2(uv.x,max(abs(uv.y)-1.35,0.0)));
                if(d<0.795) discard_fragment();
                for(int i=0;i<3;i++){
                    float len=0.57-0.285*float(i);
                    float2 offset=uv-float2(-0.98,-0.94*float(i)+0.94);
                    offset.x-=clamp(offset.x,-len,0.0);
                    float coverage=1.0-smoothstep(0.075,0.126,length(offset));
                    _output.color.rgb=mix(_output.color.rgb,float3(0.25,0.27,0.30),coverage);
                }
            }
            if(p.z < -1.15 && y < 4.3){
                float l=dot(_output.color.rgb,float3(0.3,0.55,0.15));
                float3 R=reflect(-normalize(_surface.view),normalize(_surface.normal));
                float soft=pow(saturate(dot(R,normalize(float3(-0.60,0.70,0.5)))),14.0);
                float strip=smoothstep(0.92,0.99,cos(8.0*R.x-2.2*R.y))*smoothstep(0.12,0.55,R.y);
                float mask=(1.0-smoothstep(0.14,0.32,l))*(1.0-smoothstep(0.15,0.45,y-abs(x)*0.40));
                float3 piano=float3(0.014,0.017,0.024)+l*0.42+0.18*soft+0.13*strip;
                _output.color.rgb=mix(_output.color.rgb,piano,mask);
            }
            float top=5.25-0.012*x*x-0.174*pow(max(0.0,x-6.4),2.0);
            float edge=11.05-0.58*y-0.008*y*y;
            float inset=edge-x-0.65;
            float inner=x-8.26+0.31*y;
            float grip=min(inset,inner);

            grip=min(grip,2.37-y-0.95*abs(x-9.20));
            float dist=min(max(top-y,2.85-y),edge-x);
            float inside=min(dist-0.56,9.92-x-0.24*y);
            if(y < -3.1 && x>8.5 && p.z<4.85){
                float run=smoothstep(0.0,0.12,min(x-8.7,-y-4.6 + 0.10*(x-12.0)-0.16*pow(max(0.0,11.2-x),2.0)));
                float seam=12.04-0.55*(y+4.0)-0.016*pow(abs(y+4.0),2.0);
                float t=seam-x;
                float shade=0.54+0.12*_surface.normal.y+0.14*_surface.normal.z;
                float3 white=float3(0.97,0.96,1.0)*shade;
                float fill=smoothstep(0.37,0.48,t)*run;
                _output.color.rgb=mix(_output.color.rgb,white,fill);
                float stripe=1.0-smoothstep(0.38,0.43,abs(t));
                _output.color.rgb=mix(_output.color.rgb,float3(0.01,0.012,0.018),stripe*smoothstep(3.7,4.5,-y));
            }
            if(p.z > -1.15 && dist>0.0 && (p.z>=4.85 || y>= -3.1) && grip<0.0){
                float light=dot(_output.color.rgb,float3(0.3,0.55,0.15));
                float panel=smoothstep(0.0,0.08,inside);
                float tone=mix(0.005,0.026,panel);
                float glint=0.05*exp(-pow(abs(dist-0.07)*19.0,2.0));
                _output.color.rgb=float3(0.93,0.97,1.1)*(tone*light+glint+0.003);
            }
            """
        ]
    }
}
extension PadScene {
    private func triggerStop(_ side: Float) {
        let mount = SCNNode()
        mount.simdPosition = SIMD3(side * 7.73, 7.51, 1.81)
        mount.simdEulerAngles.z = -side * 0.065
        model.addChildNode(mount)
        func shell(
            _ profile: [(Float, Float, Float)], _ gray: CGFloat, _ spec: CGFloat, _ y: Float = 0
        ) -> SCNNode {
            var points = [SCNVector3]()
            var indices = [Int32]()
            let half = 24
            let count = 2 * (half + 1)
            for (j, (radius, stem, z)) in profile.enumerated() {
                for k in 0..<count {
                    let lower = k > half
                    let theta = Float(k % (half + 1)) / Float(half) * .pi + (lower ? .pi : 0)
                    points.append(
                        SCNVector3(
                            CGFloat(radius * cos(theta)),
                            CGFloat((lower ? -stem : stem) + radius * sin(theta)), CGFloat(z)))
                    if j > 0 {
                        let a = Int32((j - 1) * count + k)
                        let b = Int32((j - 1) * count + (k + 1) % count)
                        let n = Int32(count)
                        indices += [a, b, b + n, a, b + n, a + n]
                    }
                }
            }
            var normals = [SIMD3<Float>](repeating: .zero, count: points.count)
            for i in stride(from: 0, to: indices.count, by: 3) {
                let a = Int(indices[i])
                let b = Int(indices[i + 1])
                let c = Int(indices[i + 2])
                let v = simd_cross(
                    SIMD3<Float>(points[b]) - SIMD3<Float>(points[a]),
                    SIMD3<Float>(points[c]) - SIMD3<Float>(points[a]))
                for k in [a, b, c] { normals[k] += v }
            }
            let g = SCNGeometry(
                sources: [
                    SCNGeometrySource(vertices: points),
                    SCNGeometrySource(normals: normals.map { SCNVector3(simd_normalize($0)) }),
                ], elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
            let mat = SCNMaterial()
            mat.lightingModel = .blinn
            mat.diffuse.contents = NSColor(white: gray, alpha: 1)
            mat.specular.contents = NSColor(white: spec, alpha: 1)
            mat.shininess = 0.46
            mat.isDoubleSided = true
            g.materials = [mat]
            let n = SCNNode(geometry: g)
            n.simdPosition.y = y
            mount.addChildNode(n)
            return n
        }
        _ = shell(
            [
                (0.825, 1.35, 0.08), (0.79, 1.35, 0.135), (0.72, 1.35, 0.13), (0.63, 1.35, 0.07),
                (0.51, 1.35, -0.08), (0.42, 1.35, -0.17),
            ], 0.89, 0.25)
        _ = shell(
            [
                (0.46, 1.35, -0.14), (0.43, 1.35, -0.165), (0.398, 1.35, -0.23), (0.36, 1.35, -0.32),
                (0.01, 1.35, -0.33), (0.001, 0.001, -0.33),
            ], 0.055, 0.08)
        let cap = shell(
            [
                (0.35, 0.44, -0.31), (0.405, 0.44, -0.10), (0.426, 0.44, 0.12), (0.416, 0.44, 0.27),
                (0.36, 0.44, 0.375), (0.248, 0.44, 0.425), (0.12, 0.44, 0.45), (0.001, 0.001, 0.46),
            ], 0.135, 0.50, 0.94)
        let name = side > 0 ? "stop-L" : "stop-R"
        cap.name = name
        stopCaps[name] = cap
    }
}
extension PadScene {
    fileprivate func functionKey(_ side: Float) {
        let key = SCNNode()
        key.name = side > 0 ? "Fn-L" : "Fn-R"
        key.simdPosition = SIMD3(side * 6.22, -3.74, -4.64)
        model.addChildNode(key)
        func part(
            _ w: CGFloat, _ length: CGFloat, _ h: CGFloat, _ r: CGFloat, _ tone: CGFloat, _ y: Float,
            _ z: Float
        ) {
            let g = SCNBox(width: w, height: length, length: h, chamferRadius: r)
            g.chamferSegmentCount = 8
            let m = SCNMaterial()
            m.lightingModel = .blinn
            m.diffuse.contents = NSColor(white: tone, alpha: 1)
            m.specular.contents = NSColor(white: 0.45, alpha: 1)
            m.shininess = 0.55
            g.materials = [m]
            let n = SCNNode(geometry: g)
            n.simdPosition = SIMD3(0, y, z)
            key.addChildNode(n)
        }
        part(2.88, 0.29, 0.42, 0.12, 0.035, 0.01, -0.015)
        let levels: [(Float, Float, Float)] = [
            (-0.106, 1.23, 1.77), (-0.09, 1.30, 1.84), (-0.045, 1.35, 1.89),
            (0.04, 1.38, 1.92), (0.18, 1.38, 1.92), (0.26, 1.36, 1.89),
            (0.33, 1.32, 1.82), (0.39, 1.26, 1.66), (0.46, 1.19, 1.43),
            (0.55, 1.11, 1.24), (0.66, 1.04, 1.08), (0.79, 0.99, 0.96),
            (0.93, 0.97, 0.87), (1.07, 0.97, 0.81), (1.23, 0.99, 0.775),
            (1.52, 1.04, 0.756), (1.82, 1.075, 0.75), (2.65, 1.08, 0.75),
            (2.94, 1.08, 0.744), (3.32, 1.07, 0.728), (3.56, 1.05, 0.70),
            (3.65, 1.02, 0.67), (3.71, 0.98, 0.61), (3.74, 0.91, 0.51),
            (3.75, 0.86, 0.38),
        ]
        let count = 64
        var points = [SIMD3<Float>]()
        var indices = [Int32]()
        for (z, w, reach) in levels {
            for i in 0..<count {
                let a = Float(i) * 2 * Float.pi / Float(count)
                func shape(_ x: Float) -> Float { copysignf(powf(abs(x), 0.25), x) }
                let y = (0.21 - reach) * 0.5 + (0.21 + reach) * 0.5 * shape(sin(a))
                points.append(SIMD3(w * shape(cos(a)), y, z))
            }
        }
        for j in 0..<levels.count - 1 {
            for i in 0..<count {
                let a = Int32(j * count + i)
                let b = Int32(j * count + (i + 1) % count)
                let step = Int32(count)
                indices += [a, b, a + step, b, b + step, a + step]
            }
        }
        let last = Int32(points.count - count)
        for i in 1..<count - 1 {
            let k = Int32(i)
            indices += [0, k + 1, k, last, last + k, last + k + 1]
        }
        var normals = [SIMD3<Float>](repeating: .zero, count: points.count)
        for i in stride(from: 0, to: indices.count, by: 3) {
            let a = Int(indices[i])
            let b = Int(indices[i + 1])
            let c = Int(indices[i + 2])
            let normal = simd_normalize(simd_cross(points[b] - points[a], points[c] - points[a]))
            for v in [a, b, c] { normals[v] += normal }
        }
        let blade = SCNGeometry(
            sources: [
                SCNGeometrySource(vertices: points.map { SCNVector3($0) }),
                SCNGeometrySource(normals: normals.map { SCNVector3(simd_normalize($0)) }),
            ],
            elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
        let skin = SCNMaterial()
        skin.lightingModel = .blinn
        skin.diffuse.contents = NSColor(white: 0.155, alpha: 1)
        skin.specular.contents = NSColor(white: 0.39, alpha: 1)
        skin.shininess = 0.48
        blade.materials = [skin]
        key.addChildNode(SCNNode(geometry: blade))
        for j in 0..<8 {
            part(2.46, 0.085, 0.066, 0.032, 0.215, -0.27 - Float(j) * 0.202, -0.113)
        }
        let g = SCNText(string: "Fn", extrusionDepth: 0.001)
        g.font = NSFont.systemFont(ofSize: 20, weight: .medium)
        g.flatness = 0.04
        let ink = SCNMaterial()
        ink.lightingModel = .constant
        ink.diffuse.contents = NSColor(white: 0.64, alpha: 1)
        g.materials = [ink]
        let label = SCNNode(geometry: g)
        let (a, b) = label.boundingBox
        label.pivot = SCNMatrix4MakeTranslation((a.x + b.x) / 2, (a.y + b.y) / 2, 0)
        label.simdScale = SIMD3(0.035, 0.04, 0.035)
        label.simdOrientation =
            simd_quatf(angle: -.pi / 2, axis: SIMD3(1, 0, 0))
            * simd_quatf(angle: .pi, axis: SIMD3(0, 1, 0))
        label.simdPosition = SIMD3(0, -0.759, 2.31)
        key.addChildNode(label)
    }
}
// End: PadScene

#endif

// MARK: - PadSceneView
// SwiftUI view that hosts the scene. Links: PadWaves.swift.
private struct PadSceneView {
    let model: PadScene
    let q: simd_quatd
    let pose: PadPose
    #if os(macOS)
    var feedback: PadFeedback?
    var effectTick: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduced
    #endif

    @MainActor func make() -> SCNView {
        let view = SCNView()
        view.scene = model.scene
        view.pointOfView = model.camera
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling2X
        return view
    }
}

#if os(macOS)
extension PadSceneView: NSViewRepresentable {
    func makeNSView(context: Context) -> SCNView { make() }
    func updateNSView(_ view: SCNView, context: Context) {
        model.apply(q, pose)
        let now = effectTick > 0 ? effectTick : CACurrentMediaTime()
        model.drawFeedback(feedback?.sample(now) ?? PadSignal(),
                           time: now, reduced: reduced)
    }
}
#else
extension PadSceneView: UIViewRepresentable {
    func makeUIView(context: Context) -> SCNView { make() }
    func updateUIView(_ view: SCNView, context: Context) { model.apply(q, pose) }
}
// End: PadSceneView
#endif

// MARK: - PadGyroView
// View that turns the model with the real pad's motion. Links: PadRawReader.swift, PadWaves.swift.
public struct PadGyroView: View {
    private let controller: GCController?

    @MainActor private final class Tracker {
        var attitude = PadAttitude()
        var last: Date?
        private var scene: PadScene?
        func model(isEdge: Bool) -> PadScene {
            if let scene { return scene }
            let model = PadScene(isEdge: isEdge)
            scene = model
            return model
        }
    }
    @State private var tracker = Tracker()

    private let isEdge: Bool
    private let stops: PadRawState
    private let muted: Bool
    #if os(macOS)
    private var feedback: PadFeedback?
    public func visualizing(_ feedback: PadFeedback) -> Self {
        var copy = self
        copy.feedback = feedback
        return copy
    }
    #endif
    private let buzzFrom: SIMD2<Float>
    private let fixed: simd_quatd?

    public init(
        controller: GCController?, isEdge: Bool = false, stops: PadRawState = .init(),
        muted: Bool = false, buzzFrom: SIMD2<Float> = .init(repeating: 2), pose: simd_quatd? = nil
    ) {
        self.fixed = pose
        self.muted = muted
        self.buzzFrom = buzzFrom
        self.controller = controller
        self.isEdge = isEdge
        self.stops = stops
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 120.0)) { timeline in
            let q = attitude(at: timeline.date)
            let gamepad = controller?.extendedGamepad
            var pose = Self.pose(gamepad)
            pose.stops = stops
            pose.muted = muted
            let now = timeline.date.timeIntervalSinceReferenceDate
            pose.shake = SIMD2(
                PadScene.shake(pull: pose.l2, from: buzzFrom.x, time: now),
                PadScene.shake(pull: pose.r2, from: buzzFrom.y, time: now))
            if let c = controller?.light?.color { pose.light = SIMD3(c.red, c.green, c.blue) }
            pose.player = controller?.playerIndex.rawValue ?? -1
            var view = PadSceneView(model: tracker.model(isEdge: isEdge), q: q, pose: pose)
            #if os(macOS)
            view.feedback = feedback
            view.effectTick = feedback?.tick() ?? 0
            #endif
            return view
        }
        .overlay(alignment: .topTrailing) {
            Button {
                tracker.attitude.reset()
            } label: {
                Image(systemName: "scope")
            }
            .buttonStyle(.borderless)
            .help("Recentre")
            .accessibilityLabel("Recentre the 3D pad")
        }
        .overlay(alignment: .bottomTrailing) {
            Text(verbatim: "3D model: AHarmlessPotato · CC BY 4.0")
                .font(.system(size: 9)).foregroundStyle(.tertiary)
        }
        .accessibilityElement(children: .contain)
    }

    private func attitude(at date: Date) -> simd_quatd {
        if let fixed { return fixed }
        guard let m = controller?.motion else { return tracker.attitude.q }
        let dt = min(date.timeIntervalSince(tracker.last ?? date), 0.1)
        if dt > 0 || tracker.last == nil {
            let a =
                m.hasGravityAndUserAcceleration
                ? SIMD3(m.gravity.x, m.gravity.y, m.gravity.z)
                : SIMD3(m.acceleration.x, m.acceleration.y, m.acceleration.z)
            tracker.attitude.update(
                gyro: SIMD3(m.rotationRate.x, m.rotationRate.y, m.rotationRate.z), accel: a, dt: dt)
            tracker.last = date
        }
        return tracker.attitude.q
    }

    private static func pose(_ g: GCExtendedGamepad?) -> PadPose {
        guard let g else { return PadPose() }
        var pose = PadPose()
        func steady(_ v: Float) -> Float { (v * 64).rounded() / 64 }
        pose.left = SIMD2(steady(g.leftThumbstick.xAxis.value), steady(g.leftThumbstick.yAxis.value))
        pose.right = SIMD2(steady(g.rightThumbstick.xAxis.value), steady(g.rightThumbstick.yAxis.value))
        pose.l2 = g.leftTrigger.value
        pose.r2 = g.rightTrigger.value
        var touch: (GCControllerDirectionPad, GCControllerDirectionPad, GCControllerButtonInput)?
        if let ds = g as? GCDualSenseGamepad {
            touch = (ds.touchpadPrimary, ds.touchpadSecondary, ds.touchpadButton)
        } else if let ds4 = g as? GCDualShockGamepad {
            touch = (ds4.touchpadPrimary, ds4.touchpadSecondary, ds4.touchpadButton)
        }
        let states: [(String, GCControllerButtonInput?)] = [
            ("a", g.buttonA), ("b", g.buttonB), ("x", g.buttonX), ("y", g.buttonY),
            ("up", g.dpad.up), ("down", g.dpad.down), ("left", g.dpad.left), ("right", g.dpad.right),
            ("l1", g.leftShoulder), ("r1", g.rightShoulder), ("menu", g.buttonMenu),
            ("options", g.buttonOptions), ("home", g.buttonHome), ("touch", touch?.2),
            ("l3", g.leftThumbstickButton), ("r3", g.rightThumbstickButton),
        ]
        pose.pressed = Set(states.filter { $0.1?.isPressed == true }.map(\.0))
        if let touch {
            pose.fingers = [touch.0, touch.1].map {
                let p = SIMD2($0.xAxis.value, $0.yAxis.value)
                return p == .zero ? nil : p
            }
        }
        return pose
    }
}
// End: PadGyroView
#endif
