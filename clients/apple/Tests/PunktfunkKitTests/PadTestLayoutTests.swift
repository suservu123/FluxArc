import SceneKit
import XCTest

@testable import PunktfunkKit

final class PadTestLayoutTests: XCTestCase {
    func testOnlyARealDualSenseShownAsOneHasItsFeatures() {
        XCTAssertTrue(PadTestLayout.auto.hasDualSenseFeatures(real: true))
        XCTAssertTrue(PadTestLayout.edge.hasDualSenseFeatures(real: true))
        XCTAssertFalse(PadTestLayout.auto.hasDualSenseFeatures(real: false))
        XCTAssertFalse(PadTestLayout.steam.hasDualSenseFeatures(real: true))
        XCTAssertFalse(PadTestLayout.dualSense.hasDualSenseFeatures(real: false))
    }

    @MainActor func testSteamModelHasEveryPartAndMoves() throws {
        let model = PadPartModel.steam2015
        let loaded = try XCTUnwrap(PadPartCacheProbe.load(model))
        let scene = PadPartScene(model, loaded: loaded)
        XCTAssertEqual(scene.missing, [])
        let button = try XCTUnwrap(scene.scene.rootNode.childNode(withName: "ButtonA", recursively: true))
        let trigger = try XCTUnwrap(scene.scene.rootNode.childNode(withName: "TriggerCapLeftJAG", recursively: true))
        let rest = button.position.z
        var input = PadPartInput()
        input.pressed = [.a]
        input.l2 = 1
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        scene.apply(input)
        SCNTransaction.commit()
        XCTAssertLessThan(button.position.z, rest)
        XCTAssertLessThan(trigger.eulerAngles.x, 0)
        guard ProcessInfo.processInfo.environment["PAD_RENDER"] != nil else { return }
        input.pressed = [.a, .y, .l1]
        input.dpad = [-1, 1]
        input.leftStick = [0.9, 0.9]
        input.rightStick = [-0.5, 0.5]
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        scene.apply(input)
        SCNTransaction.commit()
        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = scene.scene
        let side = scene.camera(back: false)
        side.position = SCNVector3(-390, 0, 0)
        side.eulerAngles.y = -.pi / 2
        for (i, camera) in [scene.camera(back: false), scene.camera(back: true), side].enumerated() {
            scene.scene.rootNode.addChildNode(camera)
            renderer.pointOfView = camera
            let image = renderer.snapshot(atTime: 0, with: CGSize(width: 800, height: 600), antialiasingMode: .multisampling4X)
            let png = image.tiffRepresentation.flatMap { NSBitmapImageRep(data: $0)?.representation(using: .png, properties: [:]) }
            try png?.write(to: URL(fileURLWithPath: "/tmp/pad-steam-\(i).png"))
        }
    }

    #if os(macOS)
    func testAutoPicksTheModelOfThePadInTheHand() {
        let auto = PadTestLayout.auto
        XCTAssertNil(auto.partModel(kind: .dualSense, name: "DualSense Wireless Controller"))
        XCTAssertNil(auto.partModel(kind: .xbox360, name: "Some Pad"))
        XCTAssertEqual(auto.partModel(kind: .xboxOne, name: "Xbox Elite Wireless Controller")?.file, "XboxElite2")
        XCTAssertEqual(auto.partModel(kind: .switchPro, name: "Pro Controller")?.file, "SwitchPro")
        XCTAssertEqual(auto.partModel(kind: .xbox360, name: "8BitDo SN30 Pro")?.file, "EightBitDo")
    }

    @MainActor func testSolidShouldersArticulateIndependently() throws {
        for model in [PadPartModel.xbox, .switchPro] {
            let scene = PadPartScene(model, loaded: try XCTUnwrap(PadPartCacheProbe.load(model)))
            func part(_ name: String) throws -> SCNNode {
                try XCTUnwrap(scene.scene.rootNode.childNode(withName: name, recursively: true))
            }
            let l1 = try part("L1"), r1 = try part("R1"), l2 = try part("L2"), r2 = try part("R2")
            let home = l1.position.y, right = r1.position.y
            let pin = l2.simdPosition
            for node in [l1,r1,l2,r2] {
                let (a,b) = node.boundingBox
                XCTAssertGreaterThan(b.y-a.y, 8)
                XCTAssertGreaterThan(b.z-a.z, 10)
            }
            let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
            renderer.scene = scene.scene
            renderer.pointOfView = scene.camera(back: false)
            for step in 0...2 {
                let value = Float(step)/2
                var input = PadPartInput()
                input.l2 = value
                if step > 0 { input.pressed = [.l1] }
                SCNTransaction.begin()
                SCNTransaction.disableActions = true
                scene.apply(input)
                scene.turn(simd_quatd(angle: 1.65, axis: simd_normalize(SIMD3(1,0.2,0))))
                SCNTransaction.commit()
                SCNTransaction.flush()
                XCTAssertEqual(l1.position.y, home - (step > 0 ? 3.63 : 0), accuracy: 0.01)
                XCTAssertEqual(r1.position.y, right, accuracy: 0.01)
                XCTAssertEqual(l2.simdPosition, pin)
                XCTAssertEqual(l2.eulerAngles.x, -CGFloat(value)*0.34, accuracy: 0.001)
                XCTAssertEqual(r2.eulerAngles.x, 0, accuracy: 0.001)
                if ProcessInfo.processInfo.environment["PAD_RENDER"] != nil {
                    let image = renderer.snapshot(atTime: 1, with: CGSize(width: 960, height: 600), antialiasingMode: .multisampling4X)
                    let png = try XCTUnwrap(NSBitmapImageRep(data: XCTUnwrap(image.tiffRepresentation))?
                        .representation(using: .png, properties: [:]))
                    try png.write(to: URL(fileURLWithPath: "/tmp/pad-case-\(model.file)-stroke\(step).png"))
                }
            }
            scene.apply(PadPartInput())
            XCTAssertEqual(l1.position.y, home, accuracy: 0.01)
            XCTAssertEqual(l2.eulerAngles.x, 0, accuracy: 0.001)
        }
    }

    @MainActor func testDpadTracksIndependentDirectionsAndRelease() throws {
        for model in PadPartModel.all {
            let scene = PadPartScene(model, loaded: try XCTUnwrap(PadPartCacheProbe.load(model)))
            let name = model.file == PadPartModel.steam2015.file ? "TrackPadCoverDirectional" : "Dpad"
            let pad = try XCTUnwrap(scene.scene.rootNode.childNode(withName: name, recursively: true))
            var materials = [SCNMaterial]()
            pad.enumerateHierarchy { node, _ in materials += node.geometry?.materials ?? [] }
            XCTAssertFalse(materials.isEmpty, model.file)
            var input = PadPartInput()
            for vector: SIMD2<Float> in [[1,0], [0,1], [-1,0], [0,-1], [-1,1], [1,-1], .zero] {
                input.dpad = vector
                scene.apply(input)
                for material in materials {
                    let direction = try XCTUnwrap(material.value(forKey: "padDirection") as? NSValue).scnVector4Value
                    XCTAssertEqual(direction.x, CGFloat(vector.x), model.file)
                    XCTAssertEqual(direction.y, CGFloat(vector.y), model.file)
                }
            }
        }
    }

    @MainActor func testEveryModelHasThePartsItNames() throws {
        for model in PadPartModel.all {
            let loaded = try XCTUnwrap(PadPartCacheProbe.load(model), model.file)
            let scene = PadPartScene(model, loaded: loaded)
            XCTAssertEqual(scene.missing, [], model.file)
            var held = PadPartInput()
            held.pressed = [.a]
            let a = scene.scene.rootNode.childNode(withName: model.file == "SteamController2015" ? "ButtonA" : "A", recursively: true)
            let rest = try XCTUnwrap(a, model.file).position.z
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            scene.apply(held)
            SCNTransaction.commit()
            XCTAssertLessThan(a!.position.z, rest, model.file)
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            scene.apply(PadPartInput())
            SCNTransaction.commit()
            guard ProcessInfo.processInfo.environment["PAD_RENDER"] != nil else { continue }
            let cases: [(String, (inout PadPartInput) -> Void, SIMD3<Double>)] = [
                ("trigger", { $0.l2 = 1; $0.r2 = 1 }, SIMD3(1, 0, 0)),
                ("stick", { $0.leftStick = [1, 1]; $0.rightStick = [-1, -1] }, SIMD3(1, 1, 0)),
                ("bumper", { $0.pressed = [.l1, .r1] }, SIMD3(1, 0, 0)),
                ("dpad", { $0.dpad = [1, 0]; $0.pressed = [.view, .menu, .home, .x, .y] }, SIMD3(1, 0, 0)),
            ]
            let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
            renderer.scene = scene.scene
            renderer.pointOfView = scene.camera(back: false)
            for (name, set, axis) in cases {
                var input = PadPartInput()
                set(&input)
                SCNTransaction.begin()
                SCNTransaction.disableActions = true
                scene.apply(input)
                scene.turn(simd_quatd(angle: name == "stick" ? 0.45 : 0.85, axis: simd_normalize(axis)))
                SCNTransaction.commit()
                SCNTransaction.flush()
                let image = renderer.snapshot(atTime: 1, with: CGSize(width: 480, height: 340), antialiasingMode: .multisampling4X)
                let png = try XCTUnwrap(NSBitmapImageRep(data: XCTUnwrap(image.tiffRepresentation))?
                    .representation(using: .png, properties: [:]))
                try png.write(to: URL(fileURLWithPath: "/tmp/pad-case-\(model.file)-\(name).png"))
            }
        }
    }
    #endif
}
