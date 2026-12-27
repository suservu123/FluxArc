#if os(macOS)
import AppKit
import SceneKit
import simd

@MainActor public final class PadFeedback {
    public var motors = SIMD2<Float>()
    public var triggers = SIMD2<Float>()
    private var pattern: [(low: Float, high: Float)] = []
    private var began = 0.0, chime = -10.0
    private static let pcm = PadChime.samples(rate: 48000)
    public init() {}
    private var fadeUntil = 0.0
    func tick() -> Double {
        let now = CACurrentMediaTime()
        if motors.max() > 0 || triggers.max() > 0
            || now < began + Double(pattern.count) * HapticDemo.motorInterval || now < chime + 1.12
        {
            fadeUntil = now + 0.6
        }
        return now < fadeUntil ? floor(now * 60) / 60 : 0
    }
    public func play(_ demo: HapticDemo?, speaker: Bool, delay: Double = 0) {
        pattern = demo?.motorSteps() ?? []
        began = CACurrentMediaTime() + delay
        chime = speaker ? began : -10
    }
    public func reset() {
        play(nil, speaker: false)
        motors = .zero
        triggers = .zero
    }
    func sample(_ time: Double) -> PadSignal {
        var out = PadSignal()
        out.motors = motors
        out.triggers = triggers
        let i = Int(floor((time - began) / HapticDemo.motorInterval))
        if pattern.indices.contains(i) { out.motors = SIMD2(pattern[i].low, pattern[i].high) }
        let pos = Int((time - chime) * 48000)
        if (0..<54000).contains(pos), Self.pcm.indices.contains(pos) {
            for k in max(0, pos - 480)...pos {
                out.level = max(out.level, abs(Self.pcm[k]))
            }
        }
        return out
    }
}

struct PadSignal {
    var motors = SIMD2<Float>()
    var triggers = SIMD2<Float>()
    var level: Float = 0
    var active: Bool { motors.max() > 0 || level > 0 }
}

@MainActor final class PadWaves {
    let root = SCNNode()
    private var envelope = SIMD3<Float>()
    private var last = -1.0
    private var glows: [SCNNode] = []
    private let power: Double

    static let senseTip = SIMD3<Float>(16.2, -11.7, 4.3)

    init(
        parent: SCNNode, gripTip: SIMD3<Float> = senseTip, lamp: SIMD3<Float> = SIMD3(4.8, 2.7, 2.7),
        reach: CGFloat = 13, power: Double = 110
    ) {
        self.power = power
        let shift = gripTip - Self.senseTip
        root.name = "Pad waves"
        for side in [1.0, -1.0] {
            let light = SCNLight()
            light.type = .omni
            light.color = NSColor(srgbRed: 0.1, green: 0.65, blue: 1, alpha: 1)
            light.intensity = 0
            light.attenuationStartDistance = reach * 0.23
            light.attenuationEndDistance = reach
            let node = SCNNode()
            node.light = light
            node.simdPosition = (gripTip + lamp) * SIMD3(Float(side), 1, 1)
            glows.append(node)
        }
        for (i, name) in ["motor-L", "motor-R", "speaker"].enumerated() {
            let node = SCNNode(geometry: Self.ribbon())
            node.name = name
            node.renderingOrder = 30 + i
            node.isHidden = true
            if i < 2 { node.simdPosition = SIMD3(i == 0 ? shift.x : -shift.x, shift.y, shift.z) }
            root.addChildNode(node)
        }
        parent.addChildNode(root)
        glows.forEach { parent.addChildNode($0) }
    }

    static func ribbon() -> SCNGeometry {
        var points = [SCNVector3]()
        var indices = [Int32]()
        var uv = [CGPoint]()
        for row in -14...14 {
            for j in 0...144 {
                let a = Int32(points.count)
                for edge in [-1.0, 1.0] {
                    points.append(SCNVector3(Double(j)/72 - 1, Double(row)/14, edge))
                    uv.append(CGPoint(x: Double(row+14)*2 + 0.5 + edge*0.4, y: Double(j)/144))
                }
                if j > 0 { indices += [a-2,a-1,a, a,a-1,a+1] }
            }
        }
        let mesh = SCNGeometry(sources: [.init(vertices: points), .init(textureCoordinates: uv)],
                               elements: [.init(indices: indices, primitiveType: .triangles)])
        mesh.boundingBox = (SCNVector3(-26,-22,-12), SCNVector3(26,10,14))
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = NSColor.white
        m.isDoubleSided = true
        m.writesToDepthBuffer = false
        m.blendMode = .screen
        m.shaderModifiers = [.geometry: """
        #pragma arguments
        float4 waveParams;
        #pragma body
        float u = _geometry.position.x;
        float v = _geometry.position.y;
        float edge = _geometry.position.z;
        float t = waveParams.x, amp = waveParams.y, side = waveParams.z;
        float taper = 1.0-u*u;
        float k = (v+1.0)*14.0;
        float layer = floor((k+0.01)/7.0);
        float strand = k-7.0*layer-3.0;
        if (side == 0.0) {
            float phi = 5.3*u-t*0.5+v*1.85;
            float h = 0.67*sin(phi)+0.33*cos(8.7*u+t*0.75+2.3*v);
            float lift = taper*(h*(0.68+0.8*abs(v))+0.26*v)*amp;
            float depth = taper*(0.95*v+0.44*cos(phi));
            _geometry.position.xyz = float3(6.8*u,2.96+1.56*lift+edge*0.26*taper,-6.6-depth);
        } else {
            // Six rings of four fine strands: born under the grip's tip, they climb the grip's
            // own axis (measured off the model) and widen, big and small by turns, breathing.
            // Each strand ripples out of step with its neighbours, so they cross like the
            // speaker's waves.
            float ring = floor((k+0.01)/4.0);
            float strand = 1.5*(k-4.0*ring-1.0);
            float pulse = fract(t/6.283185+ring/6.0);
            float size = (fmod(ring,2.0) < 0.5 ? 1.2 : 0.86) * (1.0+0.09*sin(t*0.5));
            float a = u*3.14159;
            float surf = sin(5.0*a - 1.5*t + 0.8*ring + 1.7*strand);
            float r = (1.2+5.3*sqrt(pulse))*(0.85+0.15*amp)*size + 0.12*strand + 0.5*edge;
            r *= 1.0 + 0.07*surf;
            float dx = cos(a)*r;
            float dz = sin(a)*r*1.12;
            float dy = 0.3*edge + 0.15*dx + 0.28*dz + 0.65*sin(4.0*a + 1.5*t + 0.8*ring + 1.4*strand)*sqrt(pulse);
            _geometry.position.xyz = float3(side*(16.6-2.4*pulse+dx), -14.5+11.5*pulse+dy, 5.4-4.6*pulse+dz);
        }
        """, .fragment: """
        #pragma arguments
        float4 waveParams;
        #pragma transparent
        #pragma body
        float2 xy = _surface.diffuseTexcoord*2.0-1.0;
        float k = floor((_surface.diffuseTexcoord.x+0.5)*0.5);
        float w = (xy.x-4.0*k)*1.25, x = xy.y;
        float layer = floor((k+0.01)/7.0);
        float strand = k-7.0*layer-3.0;
        float t = waveParams.x;
        float3 tint = mix(float3(0.115,0.055,0.72), float3(0.025,0.78,1.0),0.5+0.5*cos(x*4.0-t*0.5+0.065*k));
        float strength = 0.0;
        if (waveParams.z == 0.0) {
            strength = (0.22*exp(-w*w*27.0)+0.035*exp(-w*w*3.5))*(1.0-x*x);
            float flare = pow(0.5+0.5*cos(6.28*x-t+0.13*k),6.0);
            tint += float3(0.28,0.44,0.55)*flare;
        } else {
            float ring = floor((k+0.01)/4.0);
            float pulse = fract(t/6.283185+ring/6.0);
            float side = 1.5*(k-4.0*ring-1.0);
            float glint = pow(0.5+0.5*cos(6.283185*x-t+ring+side),5.0);
            strength = min(1.0, (1.0*exp(-w*w*3.5)+0.1*exp(-w*w*1.0))*(0.85+glint)*(0.82+0.18*sin(t*0.5))
                       *smoothstep(0.0,0.1,pulse)*(1.0-pulse*pulse*pulse*pulse));
            if (k>23.5 || side>2.0) strength=0.0;
            tint = mix(float3(0.04,0.085,0.97),float3(0.06,0.9,1.0),0.5+0.5*cos(x*6.283185-t+ring+1.3*side));
        }
        _output.color = float4(tint*strength*waveParams.w,strength*waveParams.w*0.86);
        """]
        mesh.materials = [m]
        return mesh
    }

    func draw(_ s: PadSignal, time: Double, reduced: Bool) {
        let dt = max(0, time-last)
        last = time
        let target = SIMD3(s.motors.x, s.motors.y, s.level)
        envelope = simd_max(target, envelope * Float(exp(-dt*11)))
        root.isHidden = envelope.max() < 0.005
        for (i, glow) in glows.enumerated() {
            let amp = Double(min(1, sqrt(envelope[i])))
            let beat = reduced ? 1 : 0.7 + 0.3 * sin(time * 14 + Double(i) * 2)
            glow.light?.intensity = envelope[i] < 0.005 ? 0 : power * amp * beat
        }
        for (i,node) in root.childNodes.enumerated() {
            let amp = Double(min(1, sqrt(envelope[i])))
            node.isHidden = envelope[i] < 0.005
            if node.isHidden { continue }
            let fade = min(1, amp*1.6)
            let phase = reduced ? 0 : (time * [4.0, 6.0, 7.0][i]).truncatingRemainder(dividingBy: 8*Double.pi)
            let params = SCNVector4(phase, amp, [1.0,-1.0,0.0][i], fade)
            node.geometry?.firstMaterial?.setValue(NSValue(scnVector4: params), forKey: "waveParams")
        }
    }
}
#endif
