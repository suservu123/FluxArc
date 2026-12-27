import XCTest
import SceneKit
import simd
@testable import PunktfunkKit

final class PadModelTests: XCTestCase {
    @MainActor func testTheModelHasEveryMovingPart() {
        XCTAssertEqual(PadScene().partNames, Set(PadScene.buttonNames + ["l2", "r2"]))
    }

    #if os(macOS)
    @MainActor func testEdgeControlsAndIndependentStops() throws {
        let edge = PadScene(isEdge: true)
        XCTAssertEqual(edge.partNames, Set(PadScene.buttonNames + ["l2", "r2"]))
        let root = edge.scene.rootNode
        for name in ["Fn-L", "Fn-R"] {
            XCTAssertNotNil(root.childNode(withName: name, recursively: true))
        }
        var pose = PadPose()
        pose.stops.rightStop = 2
        pose.angle = 2
        edge.apply(.init(ix: 0, iy: 0, iz: 0, r: 1), pose)
        XCTAssertEqual(edge.camera.camera?.fieldOfView, 12)
        XCTAssertEqual(root.childNode(withName: "stop-L", recursively: true)?.simdPosition.y, 0.94)
        XCTAssertEqual(root.childNode(withName: "stop-R", recursively: true)?.simdPosition.y, -0.94)
        pose.angle = 0
        edge.apply(.init(ix: 0, iy: 0, iz: 0, r: 1), pose)
        XCTAssertEqual(edge.camera.camera?.fieldOfView, 27)
    }
    #endif

    @MainActor func testAStillPadIsNotDrawnAgain() {
        let scene = PadScene()
        var pose = PadPose()
        let q = simd_quatd(ix: 0, iy: 0, iz: 0, r: 1)
        for _ in 0..<5 { scene.apply(q, pose) }
        XCTAssertEqual(scene.redraws, 1)
        pose.l2 = 1
        for _ in 0..<40 { scene.apply(q, pose) }
        let settled = scene.redraws
        XCTAssertLessThan(settled, 20)
        scene.apply(q, pose)
        XCTAssertEqual(scene.redraws, settled)
    }

    func testMicAndFnButtonsComeFromTheRawReport() {
        var usb = [UInt8](repeating: 0, count: 64)
        usb[0] = 0x01
        usb[10] = 0x04 | 0x20
        let state = PadRawState(report: usb)
        XCTAssertEqual(state?.mute, true)
        XCTAssertEqual(state?.leftFn, false)
        XCTAssertEqual(state?.rightFn, true)
    }

    func testAMicReportIsNeverReadAsButtons() {
        var report = [UInt8](repeating: 0xFF, count: 78)
        report[0] = 0x31
        report[1] = 0x02
        XCTAssertEqual(PadRawState.micPacket(report: report)?.count, 71)
        XCTAssertNil(PadRawState(report: report))
        report[1] = 0x01
        XCTAssertNil(PadRawState.micPacket(report: report))
    }

    func testAHeldBuzzingTriggerShakes() {
        XCTAssertGreaterThan(PadScene.shake(pull: 1, from: 0.16, time: 0.01), 0)
        XCTAssertEqual(PadScene.shake(pull: 1, from: 0.16, time: 0.06), 0)
        XCTAssertEqual(PadScene.shake(pull: 0.1, from: 0.16, time: 0.01), 0)
        XCTAssertEqual(PadScene.shake(pull: 1, from: 2, time: 0.01), 0)
    }

    func testAnEdgeIsKnownByItsName() {
        XCTAssertEqual(
            GamepadManager.edgeByName(.dualSense, name: "DualSense Edge Wireless Controller"),
            .dualSenseEdge)
        XCTAssertEqual(
            GamepadManager.edgeByName(.dualSense, name: "DualSense Wireless Controller"), .dualSense)
    }

    func testPlayerNumbersLightTheDotsThePadDoes() {
        XCTAssertEqual((-1...3).map { PadScene.playerDots($0).count }, [0, 1, 2, 3, 4])
    }
}
