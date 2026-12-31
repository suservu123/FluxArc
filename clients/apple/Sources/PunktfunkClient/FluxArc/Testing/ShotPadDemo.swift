#if os(macOS)
import GameController
import PunktfunkKit
import simd
import SwiftUI

// MARK: - ShotPadDemo
// Sample data for that recording. Links: PadHapticDemo.swift, PadWeapons.swift, PadTestLayout.swift,
// PadWaves.swift.
@MainActor
enum ShotPadDemo {
    static var controller: GCController?
    static var testing = true
    static let feedback = PadFeedback()
    static var pose: simd_quatd?
    static var weapon = PadWeapon.off
    static var buzzFrom = SIMD2<Float>(repeating: 2)
    static let changed = Notification.Name("ShotPadDemo")

    static func show(_ layout: PadTestLayout) {
        NotificationCenter.default.post(name: changed, object: layout.rawValue)
    }

    static func tilt(degrees: Double, pitch: Double) {
        let turn = simd_quatd(angle: -degrees * .pi / 180, axis: SIMD3(0, 1, 0))
        pose = simd_quatd(angle: pitch * .pi / 180, axis: SIMD3(1, 0, 0)) * turn
    }

    static func choose(_ name: String) {
        weapon = PadWeapon(rawValue: name) ?? .off
        buzzFrom = SIMD2(2, weapon.buzz)
    }

    static var demo: HapticDemo?
    private static var loop: Task<Void, Never>?

    static func rumble(_ name: String) {
        loop?.cancel()
        feedback.reset()
        demo = HapticDemo(rawValue: name)
        guard let demo else { return }
        loop = Task {
            while !Task.isCancelled {
                feedback.play(demo, speaker: false)
                try? await Task.sleep(for: .seconds(demo.seconds))
            }
        }
    }

    static func buzz(_ left: Float, _ right: Float) {
        feedback.triggers = SIMD2(left, right)
        controller?.extendedGamepad?.leftTrigger.setValue(left)
        controller?.extendedGamepad?.rightTrigger.setValue(right)
    }

    static func shoot(seconds: Double) async {
        guard let pad = controller?.extendedGamepad else { return }
        let start = CACurrentMediaTime()
        while CACurrentMediaTime() - start < seconds {
            let t = (CACurrentMediaTime() - start).truncatingRemainder(dividingBy: 0.9) / 0.9
            pad.rightTrigger.setValue(Float(min(1, max(0, sin(t * .pi) * 1.25))))
            try? await Task.sleep(for: .milliseconds(16))
        }
        pad.rightTrigger.setValue(1)
    }

    static func play(seconds: Double) async {
        guard let pad = controller?.extendedGamepad else { return }
        let buttons = [pad.buttonA, pad.buttonB, pad.buttonX, pad.buttonY, pad.leftShoulder, pad.rightShoulder]
        let start = CACurrentMediaTime()
        while CACurrentMediaTime() - start < seconds {
            let t = CACurrentMediaTime() - start
            pad.leftThumbstick.setValueForXAxis(Float(cos(t * 4)), yAxis: Float(sin(t * 4)))
            pad.rightThumbstick.setValueForXAxis(Float(sin(t * 4)), yAxis: Float(cos(t * 4)))
            pad.leftTrigger.setValue(Float(max(0, sin(t * 3))))
            pad.rightTrigger.setValue(Float(max(0, -sin(t * 3))))
            for (i, button) in buttons.enumerated() { button.setValue(Int(t * 5) % buttons.count == i ? 1 : 0) }
            try? await Task.sleep(for: .milliseconds(16))
        }
        for button in buttons + [pad.leftTrigger, pad.rightTrigger] { button.setValue(0) }
        pad.leftThumbstick.setValueForXAxis(0, yAxis: 0)
        pad.rightThumbstick.setValueForXAxis(0, yAxis: 0)
    }
}
// End: ShotPadDemo
#endif
