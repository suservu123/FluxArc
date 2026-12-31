#if os(macOS)
import AppKit
import SceneKit

// MARK: - PadTriggerBuzz
// Waves and light shown while the triggers rumble. Links: PadWaves.swift.
@MainActor final class PadTriggerBuzz {
    private let wave = SCNNode(geometry: PadWaves.ribbon())
    private let glow = SCNNode()
    private let side: Double
    private let strength: Double
    private var level: Float = 0
    private var last = 0.0

    convenience init(trigger: SCNNode, in parent: SCNNode) {
        let box = trigger.boundingBox
        let middle = SCNVector3(
            (box.min.x + box.max.x) / 2, (box.min.y + box.max.y) / 2, (box.min.z + box.max.z) / 2)
        self.init(at: parent.convertPosition(middle, from: trigger), in: parent)
    }

    init(at place: SCNVector3, in parent: SCNNode, facingBack: Bool = false, size: Float = 1) {
        side = (place.x < 0) != facingBack ? 1 : -1
        strength = facingBack ? 8 : 2600
        wave.name = "trigger wave"
        wave.pivot = SCNMatrix4MakeTranslation(CGFloat(side) * 15.4, -8.75, 3.1)
        wave.position = place
        wave.eulerAngles = SCNVector3(facingBack ? 0.45 : -0.45, facingBack ? 0 : .pi, CGFloat(side) * 0.3)
        wave.simdScale = SIMD3(repeating: 2.7 * size)
        wave.renderingOrder = 40
        wave.isHidden = true
        let light = SCNLight()
        light.type = .omni
        light.color = NSColor(srgbRed: 0.1, green: 0.65, blue: 1, alpha: 1)
        light.intensity = 0
        light.attenuationStartDistance = facingBack ? 0.2 : 25
        light.attenuationEndDistance = facingBack ? 1.9 : 95
        glow.light = light
        glow.position = facingBack
            ? SCNVector3(place.x, place.y + 1, place.z - 11)
            : SCNVector3(place.x * 1.1, place.y + 10, place.z + 38)
        parent.addChildNode(wave)
        parent.addChildNode(glow)
    }

    func draw(_ target: Float, time: Double, reduced: Bool) {
        level = max(target, level * Float(exp(-max(0, time - last) * 11)))
        last = time
        wave.isHidden = level < 0.01
        let amp = Double(min(1, sqrt(level)))
        glow.light?.intensity = wave.isHidden ? 0 : strength * amp * (reduced ? 1 : 0.7 + 0.3 * sin(time * 38))
        guard !wave.isHidden else { return }
        let phase = reduced ? 0 : (time * 8).truncatingRemainder(dividingBy: 8 * Double.pi)
        wave.geometry?.firstMaterial?.setValue(
            NSValue(scnVector4: SCNVector4(phase, amp, side, min(1, amp * 1.6))), forKey: "waveParams")
    }
}
// End: PadTriggerBuzz
#endif
