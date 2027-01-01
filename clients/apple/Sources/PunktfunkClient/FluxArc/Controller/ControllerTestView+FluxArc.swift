import PunktfunkShared
import GameController
import PunktfunkKit
import simd
import SwiftUI

#if !os(tvOS)

// MARK: - ControllerTestView
// FluxArc additions to the controller test page. Links: ShotPadDemo.swift, PadWeapons.swift,
// PadHapticDemo.swift, PadCarousel.swift.
extension ControllerTestView {
    // MARK: - Layout
    // Panel content and pad picker. Links: ShotPadDemo.swift, PadModel3D.swift, PadPartModel.swift,
    // PadTestLayout.swift.
    @ViewBuilder var panelContent: some View {
        if let shotPads {
            ForEach(shotPads) { pad in
                shotPanel(pad)
            }
        } else if let active = current {
            modelPicker
            livePanel(active)
        } else {
            #if os(macOS)
            modelPicker.onReceive(NotificationCenter.default.publisher(for: ShotPadDemo.changed)) { note in
                layout = (note.object as? String).flatMap(PadTestLayout.init) ?? layout
                weapon = ShotPadDemo.weapon
                rumbleDemo = ShotPadDemo.demo
                pageTesting = ShotPadDemo.testing
            }
            #else
            modelPicker
            #endif
            #if os(macOS)
            if let model = layout.partModel(kind: nil, name: "") {
                testable(ready: ShotPadDemo.controller != nil) {
                    PadPartView(model: model, controller: ShotPadDemo.controller, pose: ShotPadDemo.pose)
                        .visualizing(ShotPadDemo.feedback)
                }
            } else if layout.isModel(real: false) {
                testable(ready: ShotPadDemo.controller != nil, triggers: true) {
                    PadGyroView(
                        controller: ShotPadDemo.controller, isEdge: layout == .edge,
                        buzzFrom: ShotPadDemo.buzzFrom, pose: ShotPadDemo.pose)
                        .visualizing(ShotPadDemo.feedback)
                        .id(layout)
                        .frame(maxWidth: .infinity, minHeight: 460, maxHeight: 460)
                }
            }
            #endif
            ContentUnavailableView {
                Label(L10n.applePadtestNoneTitle, systemImage: "gamecontroller")
            } description: {
                Text(L10n.applePadtestNoneConnect)
            }
            .frame(maxWidth: .infinity, minHeight: 220)
        }
    }

    func padPicker(_ active: GamepadManager.DiscoveredController) -> some View {
        Picker(L10n.appleFluxController, selection: Binding(
            get: { active.id }, set: { pickedID = $0 })
        ) {
            ForEach(Array(testablePads.enumerated()), id: \.element.id) { i, pad in
                Text("\(i + 1). \(pad.name)").tag(pad.id)
            }
        }
        .pickerStyle(.menu)
    }
    // End: Layout

    // MARK: - Input
    // Reads the pad and reacts to changes.
    func pollInput() {
        guard let gp = current?.controller.extendedGamepad else {
            if liveSnap != nil { liveSnap = nil; liveSig = "" }
            return
        }
        let snap = Self.snapshot(gp, controller: current?.controller)
        pollTick += 1
        if pollTick % 4 == 1 { motionSig = Self.motionSignature(snap) }
        let sig = Self.signature(snap, motion: motionSig)
        if sig != liveSig { liveSig = sig; liveSnap = snap }
    }

    static func signature(_ s: InputSnapshot, motion: String) -> String {
        func q(_ v: Float) -> Int { Int((v * 100).rounded()) }
        func qd(_ v: Double) -> Int { Int((v * 100).rounded()) }
        var out = "\(q(s.leftStick.x)),\(q(s.leftStick.y)),\(s.leftStick.pressed)"
        out += "|\(q(s.rightStick.x)),\(q(s.rightStick.y)),\(s.rightStick.pressed)"
        out += "|\(q(s.leftTrigger)),\(q(s.rightTrigger))|"
        out += s.buttons.map { $0.1 ? "1" : "0" }.joined()
        if let t = s.touchpad {
            out += "|\(t.clicked)\(t.primary.map { "\(q(Float($0.x))),\(q(Float($0.y)))" } ?? "-")"
            out += "\(t.secondary.map { "\(q(Float($0.x))),\(q(Float($0.y)))" } ?? "-")"
        }
        out += motion
        return out
    }

    static func motionSignature(_ s: InputSnapshot) -> String {
        func qd(_ v: Double) -> Int { Int((v * 100).rounded()) }
        guard let m = s.motion else { return "" }
        return "|\(qd(m.gyro.x)),\(qd(m.gyro.y)),\(qd(m.gyro.z)),\(qd(m.accel.x)),\(qd(m.accel.y)),\(qd(m.accel.z))"
    }
    // End: Input

    // MARK: - Rumble
    // Motor test controls. Links: PadCarousel.swift, PadTestReveal.swift, PadWeapons.swift,
    // DesignSystem.swift.
    func motor(_ name: LocalizedStringResource, _ value: Binding<Double>) -> some View {
        #if os(tvOS)
        Toggle(name, isOn: Binding(get: { value.wrappedValue > 0 }, set: { value.wrappedValue = $0 ? 0.75 : 0 }))
        #else
        HStack {
            Slider(value: value, in: 0...1) { Text(name) }
            Text(verbatim: "\(Int((value.wrappedValue * 255).rounded()))")
                .monospaced().frame(width: 32, alignment: .trailing)
        }
        #endif
    }

    func setBuzz(_ from: Float) {
        #if os(macOS)
        if triggerTarget != .right { buzzFrom.x = from }
        if triggerTarget != .left { buzzFrom.y = from }
        #endif
    }

    #if os(macOS)
    static let rumbles: [HapticDemo?] = [nil, .heartbeat, .rain, .engine, .footsteps, .leftRight, .sweep]

    var testing: Bool { pageTesting || !embedded }

    @ViewBuilder
    func testable<Model: View>(
        ready: Bool = true, triggers: Bool = false, @ViewBuilder _ model: () -> Model
    ) -> some View {
        VStack(spacing: 6) {
            if ready && triggers { PadTestReveal(on: testing) { weaponBar } }
            model()
            if ready {
                PadTestReveal(on: testing, hint: String(localized: L10n.appleFluxHoldBTest)) {
                    if canRumble { rumbleBar } else {
                        Text(verbatim: String(localized: L10n.appleFluxNoRumble))
                            .font(.geist(13, relativeTo: .callout)).foregroundStyle(.secondary)
                    }
                }
            }
            if ready && embedded {
                Text(verbatim: String(localized: L10n.appleFluxHoldBStop))
                    .font(.geist(12, relativeTo: .footnote)).foregroundStyle(DS.accent)
                    .opacity(testing ? 1 : 0)
                    .animation(.smooth(duration: 0.3), value: testing)
                    .accessibilityHidden(!testing)
            }
        }
    }

    var canRumble: Bool { current.map { $0.isDualSense || $0.hasHaptics } ?? true }

    var weaponBar: some View {
        PadCarousel(
            title: String(localized: L10n.appleFluxTriggerLabel), items: PadWeapon.allCases, selection: weapon,
            name: \.rawValue, icon: \.icon, select: choose)
    }

    var rumbleBar: some View {
        let own = linked ? weapon.haptic : nil
        return HStack(spacing: 8) {
            if (current?.isDualSense ?? true) && layout.isModel(real: true) {
                Button {
                    linked.toggle()
                    fire = PadTriggerFire()
                    playSelection()
                } label: {
                    Image(systemName: "link")
                        .foregroundStyle(linked ? Color.accentColor : Color.secondary)
                        .frame(width: 34, height: 34)
                        .contentShape(Circle())
                        .padGlass(linked)
                }
                .buttonStyle(.plain)
                .help(linked ? L10n.appleFluxRumbleLinked : L10n.appleFluxLinkRumble)
                .accessibilityLabel(L10n.appleFluxLinkTriggerRumble)
                .accessibilityAddTraits(linked ? .isSelected : [])
                .padTestDrop(0)
            }
            PadCarousel(
                title: String(localized: L10n.appleFluxRumbleShort), items: linked ? [own] : Self.rumbles, selection: linked ? own : rumbleDemo,
                name: { $0?.rawValue ?? String(localized: L10n.commonOff) }, icon: { $0?.icon ?? "nosign" },
                select: { rumbleDemo = $0; playSelection() })
                .disabled(linked)
                .grayscale(linked ? 1 : 0)
                .opacity(linked ? 0.4 : 1)
        }
        .onReceive(Timer.publish(every: 1.0 / 120.0, on: .main, in: .common).autoconnect()) { _ in
            guard linked, let gp = current?.controller.extendedGamepad else { return }
            pulled(gp.rightTrigger.value)
        }
    }
    // End: Rumble

    // MARK: - Demos
    // Choosing and playing test patterns. Links: PadHapticDemo.swift, PadWeapons.swift,
    // DefaultsKeys.swift.
    func choose(_ next: PadWeapon) {
        weapon = next
        fire = PadTriggerFire()
        if linked { stopRumble() }
        let force = Float(UserDefaults.standard.object(forKey: DefaultsKey.padTriggerStrength) as? Double ?? 1)
        tester.applyTrigger(next.left.scaled(force), right: false)
        tester.applyTrigger(next.right.scaled(force), right: true)
        buzzFrom = .init(2, next.buzz)
    }

    func playSelection() {
        stopRumble()
        if !linked, let rumbleDemo { play(rumbleDemo, repeating: true) }
    }

    func pulled(_ pull: Float) {
        guard let demo = weapon.haptic else { return }
        switch fire.step(weapon, pull: pull) {
        case .once: play(demo, repeating: false)
        case .loop: play(demo, repeating: true)
        case .stop: stopRumble()
        case nil: break
        }
    }

    func play(_ demo: HapticDemo, repeating: Bool) {
        stopRumble()
        let controller = current?.controller
        let strength = Float(UserDefaults.standard.object(forKey: DefaultsKey.padRumbleStrength) as? Double ?? 1)
        rumbleLoop = Task { @MainActor in
            repeat {
                guard current?.isDualSense == true else {
                    guard canRumble else { return }
                    feedback.play(demo, speaker: false)
                    for step in demo.motorSteps() {
                        guard !Task.isCancelled else { return }
                        sendRumble(SIMD2(step.low, step.high))
                        try? await Task.sleep(for: .seconds(HapticDemo.motorInterval))
                    }
                    if !Task.isCancelled { sendRumble() }
                    continue
                }
                let wired = haptics.play(demo, strength: strength)
                if !wired { _ = haptics.playOverBluetooth(demo, on: controller, strength: 3 * strength) { _ in } }
                feedback.play(demo, speaker: false, delay: wired ? 0 : 0.03)
                try? await Task.sleep(for: .seconds(demo.seconds))
            } while repeating && !Task.isCancelled
        }
    }
    // End: Demos

    // MARK: - Triggers
    // Trigger motors and weapon effects. Links: PadWeapons.swift.
    @ViewBuilder var triggerMotors: some View {
        if tester.hasTriggerMotors {
            triggerMotor(String(localized: L10n.appleFluxLeftMotor), $triggerBuzz.x)
            triggerMotor(String(localized: L10n.appleFluxRightMotor), $triggerBuzz.y)
            Text(L10n.appleFluxMotorNote)
                .font(.geist(12, relativeTo: .caption)).foregroundStyle(.secondary)
                .onReceive(Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()) { _ in
                    buzzPulledTriggers()
                }
        }
    }

    private func triggerMotor(_ name: String, _ level: Binding<Double>) -> some View {
        LabeledContent(name) { Slider(value: level, in: 0...1).accessibilityLabel(name) }
    }

    func buzzPulledTriggers() {
        guard tester.hasTriggerMotors, let pad = current?.controller.extendedGamepad else { return }
        let pulling = testing
        let next = SIMD2(
            max(Float(triggerBuzz.x), pulling ? pad.leftTrigger.value : 0),
            max(Float(triggerBuzz.y), pulling ? pad.rightTrigger.value : 0))
        guard next != feedback.triggers else { return }
        feedback.triggers = next
        sendRumble()
    }

    func sendRumble(_ step: SIMD2<Float> = .zero) {
        let grips = simd_max(feedback.motors, step)
        tester.rumble(
            low: grips.x, high: grips.y, leftTrigger: feedback.triggers.x, rightTrigger: feedback.triggers.y)
    }

    func stopRumble() {
        rumbleLoop?.cancel()
        haptics.stop()
        if let current, !current.isDualSense { tester.rumble(low: 0, high: 0) }
        feedback.reset()
    }

    func resetWeapons() {
        stopRumble()
        weapon = .off
        rumbleDemo = nil
        linked = false
        fire = PadTriggerFire()
        tester.resetTriggers()
    }
    #endif
    // End: Triggers
}
// End: ControllerTestView
#endif
