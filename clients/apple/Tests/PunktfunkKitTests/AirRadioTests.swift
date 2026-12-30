#if os(macOS)
import notify
import XCTest
@testable import PunktfunkKit

final class AirRadioTests: XCTestCase {
    private let space = "io.unom.punktfunk.test.airradio.\(getpid())"

    private func holder() -> UInt64 {
        var token: Int32 = NOTIFY_TOKEN_INVALID, state: UInt64 = 0
        notify_register_check(space + ".hold", &token)
        defer { notify_cancel(token) }
        notify_get_state(token, &state)
        return state
    }

    func testTheOldStreamsEndKeepsTheNewStreamsPause() {
        let channel = AirRadioChannel(space: space)
        let old = NSObject(), new = NSObject()
        let me = UInt64(getpid())
        channel.begin(ObjectIdentifier(old))
        XCTAssertEqual(holder(), 0)
        channel.set(ObjectIdentifier(old), true)
        XCTAssertEqual(holder(), me)
        channel.begin(ObjectIdentifier(new))
        channel.set(ObjectIdentifier(new), true)
        channel.end(ObjectIdentifier(old))
        XCTAssertEqual(holder(), me)
        channel.set(ObjectIdentifier(old), true)
        channel.set(ObjectIdentifier(new), false)
        XCTAssertEqual(holder(), 0, "a finished stream can't ask again")
        channel.set(ObjectIdentifier(new), true)
        channel.releaseAll()
        channel.set(ObjectIdentifier(new), true)
        XCTAssertEqual(holder(), 0, "turning the setting off holds until the next stream")
    }

    func testOnlyAStreamOverWiFiNeedsThePause() {
        XCTAssertFalse(AirRadio.needsPause(direct: .wired, physical: [.wifi, .wired]))
        XCTAssertTrue(AirRadio.needsPause(direct: .wifi, physical: [.wired, .wifi]))
        XCTAssertFalse(AirRadio.needsPause(direct: .other, physical: [.other, .wired, .wifi]), "VPN over Ethernet")
        XCTAssertTrue(AirRadio.needsPause(direct: .other, physical: [.other, .wifi, .wired]), "VPN over Wi-Fi")
        XCTAssertTrue(AirRadio.needsPause(direct: .other, physical: []))
    }

    func testAPauseIsClaimedOnlyWhenTheHelperSaysSo() {
        func state(_ code: UInt64, pid: UInt64 = 7, helper: Bool = true, wanted: Bool = true,
                   streaming: Bool = true, on: Bool? = true) -> AirRadioChannel.State {
            AirRadioChannel.state(answer: pid << 8 | code, helper: helper, wanted: wanted,
                                  streaming: streaming, pid: 7, radioOn: on)
        }
        XCTAssertEqual(state(2, on: false), .paused)
        XCTAssertEqual(state(2, on: true), .waiting)
        XCTAssertEqual(state(2, pid: 8, on: false), .waiting)
        XCTAssertEqual(state(2, helper: false, on: false), .noHelper)
        XCTAssertEqual(state(3, on: false), .alreadyOff)
        XCTAssertEqual(state(4, on: nil), .noRadio)
        XCTAssertEqual(state(6), .pauseFailed)
        XCTAssertEqual(state(1, wanted: false), .notNeeded)
        XCTAssertEqual(state(1, wanted: false, streaming: false), .idle)
        XCTAssertEqual(state(5, wanted: false, streaming: false), .restoring)
        XCTAssertEqual(state(7, wanted: false, streaming: false), .restoreFailed)
    }
}
#endif
