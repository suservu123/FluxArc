#if os(macOS)
import GameController
import SceneKit
import SwiftUI

// MARK: - PadPartInput
// Input state that the part model shows.
public struct PadPartInput: Equatable, Sendable {
    public enum Control: Hashable, Sendable {
        case a, b, x, y, view, menu, home, l1, r1, l3, r3
    }

    public var pressed: Set<Control> = []
    public var l2: Float = 0, r2: Float = 0
    public var leftStick = SIMD2<Float>(), rightStick = SIMD2<Float>(), dpad = SIMD2<Float>()

    public init() {}

    public init(_ pad: GCExtendedGamepad) {
        let buttons: [(Control, GCControllerButtonInput?)] = [
            (.a, pad.buttonA), (.b, pad.buttonB), (.x, pad.buttonX), (.y, pad.buttonY),
            (.view, pad.buttonOptions), (.menu, pad.buttonMenu), (.home, pad.buttonHome),
            (.l1, pad.leftShoulder), (.r1, pad.rightShoulder), (.l3, pad.leftThumbstickButton),
            (.r3, pad.rightThumbstickButton),
        ]
        pressed = Set(buttons.filter { $0.1?.isPressed == true }.map(\.0))
        l2 = pad.leftTrigger.value
        r2 = pad.rightTrigger.value
        leftStick = .init(pad.leftThumbstick.xAxis.value, pad.leftThumbstick.yAxis.value)
        rightStick = .init(pad.rightThumbstick.xAxis.value, pad.rightThumbstick.yAxis.value)
        dpad = .init(pad.dpad.xAxis.value, pad.dpad.yAxis.value)
    }
}
// End: PadPartInput

// MARK: - PadPartModel
// Which model file and grip points each controller uses. Links: PadWaves.swift.
public struct PadPartModel: Sendable {
    enum Motion: Sendable {
        case button(PadPartInput.Control)
        case leftTrigger, rightTrigger
        case stick, rightStick
        case dpadPad
        case touchPad
    }

    let file: String
    let parts: [String: Motion]
    var ambient = 40.0
    var gripTip = PadWaves.senseTip
    var hasOneMotor = false
    public let credit: String

    public static let steam2015 = PadPartModel(
        file: "SteamController2015",
        parts: [
            "ButtonA": .button(.a), "ButtonB": .button(.b), "ButtonX": .button(.x), "ButtonY": .button(.y),
            "ButtonSelect": .button(.view), "ButtonStart": .button(.menu), "ButtonSteam_IML": .button(.home),
            "BumperLeft": .button(.l1), "BumperRight": .button(.r1),
            "TriggerCapLeftJAG": .leftTrigger, "TriggerCapRightJAG": .rightTrigger,
            "ThumbTop29": .stick, "TrackPadCoverDirectional": .dpadPad, "TrackPadCoverSmooth": .touchPad,
        ],
        ambient: 90, gripTip: SIMD3(13.3, -11.7, 0.1),
        credit: "Steam Controller CAD: Valve · CC BY-NC-SA 4.0 (reduced, coloured)")

    private static func named(
        _ file: String, without: Set<String> = [], ambient: Double = 150, by author: String,
        gripTip: SIMD3<Float>, hasOneMotor: Bool = false
    ) -> PadPartModel {
        let all: [String: Motion] = [
            "A": .button(.a), "B": .button(.b), "X": .button(.x), "Y": .button(.y),
            "View": .button(.view), "Menu": .button(.menu), "Home": .button(.home),
            "L1": .button(.l1), "R1": .button(.r1), "L2": .leftTrigger, "R2": .rightTrigger,
            "LeftStick": .stick, "RightStick": .rightStick, "Dpad": .dpadPad,
        ]
        return PadPartModel(
            file: file, parts: all.filter { !without.contains($0.key) }, ambient: ambient, gripTip: gripTip, hasOneMotor: hasOneMotor,
            credit: "3D model: \(author) · CC BY 4.0")
    }

    public static let dualShock4 = named("DualShock4", by: "shaielwolf", gripTip: SIMD3(14.3, -10.6, 4.0))
    public static let xbox = named("XboxWireless", by: "umkhero", gripTip: SIMD3(14.8, -11.9, 0.9))
    public static let elite2 = named("XboxElite2", by: "Wee.Patt", gripTip: SIMD3(14.5, -11.3, 3.1))
    public static let switchPro = named("SwitchPro", by: "wffefefefesfrte4t4", gripTip: SIMD3(15.1, -12.1, 3.1))
    public static let steam2025 = named("SteamController2025", by: "Ranguel", gripTip: SIMD3(13.9, -12.2, 3.0))
    public static let eightBitDo = named("EightBitDo", by: "c4m5ron", gripTip: SIMD3(12, -7.5, 0.7))
    public static let gameCube = named("GameCube", without: ["L1", "View", "Home"], by: "CoryRichards", gripTip: SIMD3(15.7, -10.7, 5.0),
        hasOneMotor: true)

    static let all = [steam2015, dualShock4, xbox, elite2, switchPro, steam2025, eightBitDo, gameCube]
}
// End: PadPartModel

// MARK: - PadPartScene
// 3D scene of a controller built from separate parts. Links: PadWaves.swift, PadTriggerBuzz.swift.
@MainActor final class PadPartScene {
    let scene = SCNScene()
    private let model: PadPartModel
    private var solidShoulders: Bool {
        model.file == PadPartModel.xbox.file || model.file == PadPartModel.switchPro.file
    }
    private var nodes: [String: (node: SCNNode, home: SCNVector3)] = [:]
    private let tilt = SCNNode()
    private let dot = SCNNode(geometry: SCNSphere(radius: 3))
    private var waves: PadWaves?
    private static let waveScale: Float = 4.4
    private var buzzers: [PadTriggerBuzz] = []
    private var dotHome = SCNVector3()

    private(set) var missing: [String] = []

    private func prepareDirections(_ node: SCNNode, center: SCNVector3, radius: CGFloat) {
        node.enumerateHierarchy { child, _ in
            guard let geometry = child.geometry else { return }
            let local = child.convertPosition(center, from: node)
            for material in geometry.materials {
                let base = material.shaderModifiers?[.fragment]?.replacingOccurrences(of: "#pragma body", with: "") ?? ""
                material.shaderModifiers = [.fragment: """
                #pragma arguments
                float4 padDirection;
                #pragma body
                \(base)
                float2 xy = (scn_node.inverseModelViewTransform * float4(_surface.position,1.0)).xy;
                float2 p = (xy - float2(\(Float(local.x)),\(Float(local.y)))) / \(Float(radius));
                float2 a = abs(p);
                float edge = clamp(length(fwidth(p))*0.65, 0.015, 0.14);
                float2 wedges = smoothstep(0.0, edge, float2(a.x-a.y,a.y-a.x));
                float2 axis = step(float2(0.001), p*padDirection.xy);
                float light = dot(axis,wedges)*smoothstep(0.14,0.34,length(p));
                light *= 1.0-smoothstep(0.94,1.0,length(p))*padDirection.z;
                float arrow = abs(max(a.x,a.y)+min(a.x,a.y)*0.78-0.79);
                float tip = (1.0-smoothstep(0.025,0.025+edge,arrow))*(1.0-smoothstep(0.14,0.20,min(a.x,a.y)));
                _output.color.rgb = mix(_output.color.rgb, float3(0.012,0.21,0.83)+_output.color.rgb*0.35+tip*0.72,light);
                """]
                material.setValue(NSValue(scnVector4: SCNVector4(0,0,0,0)), forKey: "padDirection")
            }
        }
    }

    private func finishSteam(_ root: SCNNode) {
        let caps: [(String, Double, Double, String, String)] = [
            ("ButtonA",19,-22.9,"0.12,0.90,0.24",
             "min(min(seg(p,float2(-1.65,-2),float2(0,2)),seg(p,float2(0,2),float2(1.65,-2))),seg(p,float2(-1,-0.6),float2(1,-0.6)))"),
            ("ButtonB",28,-13.91,"1.0,0.08,0.05",
             "min(seg(p,float2(-1.2,-2),float2(-1.2,2)),abs(length(float2(max(0.0,p.x-0.25),abs(p.y)-1.0))-1.0)+max(0.0,-1.2-p.x))"),
            ("ButtonX",10,-13.88,"0.05,0.45,1.0",
             "seg(abs(p),float2(0),float2(1.55,2.0))"),
            ("ButtonY",19,-4.88,"1.0,0.73,0.04",
             "min(seg(p,float2(0,-2),float2(0,0)),seg(float2(abs(p.x),p.y),float2(0),float2(1.5,2)))"),
            ("ButtonSelect",-12.98,10.12,"0.8,0.83,0.88","max(abs(p.y)-0.57*p.x-0.75,p.x-0.8)"),
            ("ButtonStart",12.98,10.12,"0.8,0.83,0.88","max(abs(p.y)+0.57*p.x-0.75,-p.x-0.8)"),
            ("ButtonSteam_IML",0,11.9,"0.92,0.96,1.0",
             "min(min(abs(length(p-float2(1.8,1.5))-1.65),abs(length(p-float2(-1.65,-1.7))-1.04)),min(seg(p,float2(-1.65,-1.7),float2(1.8,1.5))-0.48,seg(p,float2(-4.8,-0.38),float2(-1.65,-1.7))))")
        ]
        for (name,x,y,color,path) in caps {
            guard let g = root.childNode(withName: name, recursively: true)?.geometry else { continue }
            let cap = SCNMaterial()
            cap.lightingModel = .physicallyBased
            cap.diffuse.contents = NSColor(white: 0.045, alpha: 1)
            cap.roughness.contents = 0.3
            g.materials = [cap]
            cap.shaderModifiers = [.fragment: """
            float seg(float2 p,float2 a,float2 b) {
                float2 v = b-a;
                return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.0,1.0));
            }
            #pragma body
            float3 point = (scn_node.inverseModelViewTransform*float4(_surface.position,1.0)).xyz;
            float2 p = point.xy-float2(\(x),\(y));
            float d = \(path);
            float aa = clamp(length(fwidth(p))*0.42,0.05,0.55);
            float mark = (1.0-smoothstep(0.36-aa,0.36+aa,d))*step(11.0,point.z);
            _output.color.rgb = mix(_output.color.rgb,float3(\(color)),mark);
            """]
        }
        for (name,sign) in [("TrackPadCoverDirectional",-1),("TrackPadCoverSmooth",1)] {
            guard let cover = root.childNode(withName: name, recursively: true), let g = cover.geometry else { continue }
            let m = SCNMaterial()
            g.materials = [m]
            m.shaderModifiers = [.fragment: """
            #pragma body
            float2 pos = (scn_node.inverseModelViewTransform*float4(_surface.position,1.0)).xy;
            float2 q = (pos-float2(\(sign).0*43.59,10.44))/20.8;
            float r = length(q);
            float satin = 0.049+0.024*q.y-0.009*q.x;
            satin += 0.045*exp(-pow(abs(r-0.963)*65.0,2.0));
            satin *= 1.0-0.72*smoothstep(0.965,1.0,r);
            if (\(sign) < 0) {
                float groove = max(min(abs(q.x),abs(q.y))-0.166, max(abs(q.x),abs(q.y))-0.83);
                satin -= 0.024*(1.0-smoothstep(-0.015,0.015,groove));
                satin += 0.038*exp(-groove*groove*2400.0);
            }
            _output.color.rgb = float3(0.91,0.95,1.0)*satin;
            """]
        }
    }

    init(_ model: PadPartModel, loaded: SCNScene) {
        self.model = model
        let root = SCNNode()
        for child in loaded.rootNode.childNodes { root.addChildNode(child) }
        if model.file == PadPartModel.steam2015.file { finishSteam(root) }
        let (low, high) = root.boundingBox
        root.position = SCNVector3(-(low.x + high.x) / 2, -(low.y + high.y) / 2, -(low.z + high.z) / 2)
        tilt.addChildNode(root)
        scene.rootNode.addChildNode(tilt)

        for (name, motion) in model.parts {
            guard let node = root.childNode(withName: name, recursively: true) else {
                missing.append(name)
                continue
            }
            node.enumerateHierarchy { child, _ in
                child.geometry = child.geometry?.copy() as? SCNGeometry
                child.geometry?.materials = (child.geometry?.materials ?? []).compactMap { $0.copy() as? SCNMaterial }
            }
            let (low, high) = node.boundingBox
            var pivot = SCNVector3((low.x + high.x) / 2, (low.y + high.y) / 2, (low.z + high.z) / 2)
            switch motion {
            case .leftTrigger, .rightTrigger:
                pivot.y = high.y - (solidShoulders ? 4 : 0)
                pivot.z = high.z - (solidShoulders ? 1 : 0)
            case .stick, .rightStick: pivot.z = low.z
            case .dpadPad:
                prepareDirections(node, center: pivot, radius: (high.x-low.x)/2)
            case .touchPad: dotHome = SCNVector3(pivot.x, pivot.y, high.z + 1)
            default: break
            }
            node.pivot = SCNMatrix4MakeTranslation(pivot.x, pivot.y, pivot.z)
            node.position = SCNVector3(node.position.x + pivot.x, node.position.y + pivot.y, node.position.z + pivot.z)
            nodes[name] = (node, node.position)
        }

        dot.geometry?.firstMaterial?.emission.contents = NSColor.systemTeal
        dot.isHidden = true
        root.addChildNode(dot)

        for (type, intensity, x, y) in [(SCNLight.LightType.ambient, model.ambient, 0.0, 0.0), (.directional, 450, -0.8, -0.5),
                                        (.directional, 220, -0.2, 0.9), (.directional, 500, 0.6, 2.6)] {
            let node = SCNNode()
            node.light = SCNLight()
            node.light?.type = type
            node.light?.intensity = intensity
            node.eulerAngles = SCNVector3(x, y, 0)
            scene.rootNode.addChildNode(node)
        }
        scene.lightingEnvironment.contents = NSImage(size: NSSize(width: 64, height: 32), flipped: false) { rect in
            NSGradient(colors: [NSColor(white: 0.01, alpha: 1), NSColor(white: 0.45, alpha: 1)])?.draw(in: rect, angle: 90)
            return true
        }
    }

    func camera(back: Bool) -> SCNNode {
        let node = SCNNode()
        node.camera = SCNCamera()
        node.camera?.fieldOfView = 28
        node.camera?.zFar = 2000
        node.position = SCNVector3(0, 0, back ? -390 : 390)
        if back { node.eulerAngles.y = .pi }
        return node
    }

    func drawFeedback(_ sent: PadSignal, time: Double, reduced: Bool) {
        var signal = sent
        if model.hasOneMotor { signal.motors = SIMD2(repeating: sent.motors.max()) }
        if waves == nil && signal.active {
            let holder = SCNNode()
            holder.simdScale = SIMD3(repeating: Self.waveScale)
            holder.simdEulerAngles.y = .pi
            tilt.addChildNode(holder)
            waves = PadWaves(parent: holder, gripTip: model.gripTip, lamp: SIMD3(1.5, 0.5, -10), reach: 105, power: 4500)
        }
        waves?.draw(signal, time: time, reduced: reduced)
        if buzzers.isEmpty && signal.triggers.max() > 0 {
            buzzers = ["L2", "R2"].compactMap { nodes[$0]?.node }.map { PadTriggerBuzz(trigger: $0, in: tilt) }
        }
        for (i, buzz) in buzzers.enumerated() where i < 2 {
            buzz.draw(signal.triggers[i], time: time, reduced: reduced)
        }
    }

    func turn(_ q: simd_quatd) {
        tilt.simdOrientation = simd_quatf(ix: Float(q.imag.x), iy: Float(q.imag.y), iz: Float(q.imag.z), r: Float(q.real))
    }

    func apply(_ input: PadPartInput) {
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.05
        defer { SCNTransaction.commit() }
        for (name, motion) in model.parts {
            guard let (node, home) = nodes[name] else { continue }
            var depth: CGFloat = 0, turn = SCNVector3(), lit = false
            var pull: CGFloat = 0, strength: CGFloat = 1
            var left = false
            if case .leftTrigger = motion { left = true }
            switch motion {
            case .button(let control):
                lit = input.pressed.contains(control)
                depth = lit ? 1.8 : 0
                if control == .l1 || control == .r1 {
                    (depth, pull) = (0, lit ? (solidShoulders ? 1.65 : 1.2) : 0)
                }
            case .leftTrigger, .rightTrigger:
                let value = CGFloat(left ? input.l2 : input.r2)
                if solidShoulders {
                    let travel = min(1, max(0, value))
                    turn.x = -travel * 0.34
                    strength = travel
                    lit = travel > 0
                    break
                }
                turn.x = -value * 0.22
                (pull, strength) = (value, 0.25 + 0.75 * value)
                lit = value > 0.02
            case .stick, .rightStick:
                var stick = input.leftStick, click = PadPartInput.Control.l3
                if case .rightStick = motion { (stick, click) = (input.rightStick, .r3) }
                turn = SCNVector3(CGFloat(-stick.y) * 0.35, CGFloat(stick.x) * 0.35, 0)
                lit = input.pressed.contains(click)
                depth = lit ? 1.5 : 0
            case .dpadPad:
                let isDish = model.file == PadPartModel.steam2015.file
                let tilt: CGFloat = isDish ? 0.045 : 0.09
                turn = SCNVector3(CGFloat(-input.dpad.y) * tilt, CGFloat(input.dpad.x) * tilt, 0)
                let direction = SCNVector4(CGFloat(input.dpad.x), CGFloat(input.dpad.y), isDish ? 1 : 0, 0)
                node.enumerateHierarchy { child, _ in
                    child.geometry?.materials.forEach {
                        $0.setValue(NSValue(scnVector4: direction), forKey: "padDirection")
                    }
                }
                node.eulerAngles = turn
                continue
            case .touchPad:
                lit = false
                dot.isHidden = simd_length(input.rightStick) < 0.08
                let offset = input.rightStick * (16 / max(1, simd_length(input.rightStick)))
                let z = 13.34 - 0.19 * offset.x + 0.27 * offset.y + 0.0035 * simd_length_squared(offset)
                dot.position = SCNVector3(dotHome.x + CGFloat(offset.x), dotHome.y + CGFloat(offset.y), CGFloat(z + 0.8))
            }
            node.position = SCNVector3(home.x, home.y - pull * 2.2, home.z - depth)
            node.eulerAngles = turn
            let glow = lit ? NSColor(srgbRed: 0.05 * strength, green: 0.45 * strength, blue: 0.8 * strength, alpha: 1) : NSColor.black
            node.enumerateHierarchy { child, _ in
                child.geometry?.materials.forEach { $0.emission.contents = glow }
            }
        }
    }
}
// End: PadPartScene

// MARK: - PadPartCacheProbe
// Test hook for the scene cache.
enum PadPartCacheProbe {
    static func load(_ model: PadPartModel) -> SCNScene? {
        Bundle.module.url(forResource: model.file, withExtension: "usdz", subdirectory: "Models")
            .flatMap { try? SCNScene(url: $0) }
    }
}
// End: PadPartCacheProbe

// MARK: - PadPartCache
// Keeps loaded scenes for reuse.
@MainActor private enum PadPartCache {
    struct Loaded: @unchecked Sendable { let scene: SCNScene }
    static var scenes: [String: PadPartScene] = [:]

    static func scene(_ model: PadPartModel) async -> PadPartScene? {
        if let ready = scenes[model.file] { return ready }
        let file = model.file
        let loaded = await Task.detached { PadPartCache.load(file) }.value
        guard let loaded else { return nil }
        let scene = PadPartScene(model, loaded: loaded.scene)
        scenes = [file: scene]
        return scene
    }

    nonisolated static func load(_ file: String) -> Loaded? {
        guard let url = Bundle.module.url(forResource: file, withExtension: "usdz", subdirectory: "Models"),
              let scene = try? SCNScene(url: url)
        else { return nil }
        return Loaded(scene: scene)
    }
}
// End: PadPartCache

// MARK: - PadPartView
// SwiftUI view of the part model. Links: PadWaves.swift, PadModel3D.swift.
public struct PadPartView: View {
    private let model: PadPartModel
    private let controller: GCController?
    @State private var scene: PadPartScene?
    @State private var input = PadPartInput()
    @State private var back = false
    @State private var view = 0
    @State private var motion = Motion()
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var feedback: PadFeedback?
    private let pose: simd_quatd?

    private final class Motion {
        var attitude = PadAttitude()
        var drawn = simd_quatd(ix: 0, iy: 0, iz: 0, r: 1)
        var last: Date?
    }

    public func visualizing(_ feedback: PadFeedback) -> Self {
        var copy = self
        copy.feedback = feedback
        return copy
    }

    public init(model: PadPartModel, controller: GCController?, pose: simd_quatd? = nil) {
        self.pose = pose
        self.model = model
        self.controller = controller
    }

    public var body: some View {
        VStack(spacing: 8) {
            Group {
                if let scene {
                    Surface(scene: scene, input: input, back: back, view: view)
                        .id(view)
                } else {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 420, maxHeight: 420)
            HStack {
                Button("Front") { back = false; view += 1 }
                Button("Back") { back = true; view += 1 }
                if controller?.motion != nil {
                    Button("Recentre") { motion.attitude.reset() }
                }
            }
            Text(verbatim: model.credit).font(.system(size: 10)).foregroundStyle(.secondary)
        }
        .task(id: model.file) { scene = await PadPartCache.scene(model) }
        .onReceive(Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()) { now in
            follow(at: now)
            if let feedback, let scene {
                scene.drawFeedback(
                    feedback.sample(CACurrentMediaTime()), time: CACurrentMediaTime(), reduced: reduced)
            }
            let next = controller?.extendedGamepad.map(PadPartInput.init) ?? PadPartInput()
            if next != input { input = next }
        }
    }

    private func follow(at now: Date) {
        if let pose { scene?.turn(pose) }
        guard pose == nil, let m = controller?.motion, let scene else { return }
        if m.sensorsRequireManualActivation && !m.sensorsActive { m.sensorsActive = true }
        let dt = min(now.timeIntervalSince(motion.last ?? now), 0.1)
        motion.last = now
        let down = m.hasGravityAndUserAcceleration
            ? SIMD3(m.gravity.x, m.gravity.y, m.gravity.z)
            : SIMD3(m.acceleration.x, m.acceleration.y, m.acceleration.z)
        motion.attitude.update(gyro: SIMD3(m.rotationRate.x, m.rotationRate.y, m.rotationRate.z), accel: down, dt: dt)
        let q = motion.attitude.q
        if abs(simd_dot(q.vector, motion.drawn.vector)) < 0.999_999 {
            motion.drawn = q
            scene.turn(q)
        }
    }

    private struct Surface: NSViewRepresentable {
        let scene: PadPartScene
        let input: PadPartInput
        let back: Bool
        let view: Int

        final class Seen { var view = -1 }
        func makeCoordinator() -> Seen { Seen() }

        func makeNSView(context: Context) -> SCNView {
            let surface = SCNView()
            surface.backgroundColor = .clear
            surface.antialiasingMode = .multisampling4X
            surface.allowsCameraControl = true
            surface.scene = scene.scene
            return surface
        }

        func updateNSView(_ surface: SCNView, context: Context) {
            if surface.scene !== scene.scene { surface.scene = scene.scene }
            if context.coordinator.view != view {
                context.coordinator.view = view
                surface.pointOfView = scene.camera(back: back)
            }
            scene.apply(input)
        }
    }
}
// End: PadPartView
#endif
