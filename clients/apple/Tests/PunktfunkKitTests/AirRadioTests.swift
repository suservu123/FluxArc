#if os(macOS)
import notify
import ServiceManagement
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

    private final class Switch: @unchecked Sendable {
        var on = true
        var trusted = true
    }

    private func channel(_ knob: Switch = Switch()) -> AirRadioChannel {
        AirRadioChannel(space: space, enabled: { knob.on }, trusted: { _ in knob.trusted })
    }

    func testTheOldStreamsEndKeepsTheNewStreamsPause() {
        let knob = Switch(), channel = channel(knob)
        let old = NSObject(), new = NSObject()
        let me = UInt64(getpid())
        channel.begin(ObjectIdentifier(old))
        XCTAssertEqual(holder(), 0)
        channel.set(ObjectIdentifier(old), .wifi)
        XCTAssertEqual(holder(), me)
        channel.begin(ObjectIdentifier(new))
        channel.set(ObjectIdentifier(new), .wifi)
        channel.end(ObjectIdentifier(old))
        XCTAssertEqual(holder(), me)
        channel.set(ObjectIdentifier(old), .wifi)
        channel.set(ObjectIdentifier(new), .elsewhere)
        XCTAssertEqual(holder(), 0, "a finished stream can't ask again")
    }

    func testTheSettingAppliesDuringAStream() {
        let knob = Switch(), channel = channel(knob), stream = NSObject()
        knob.on = false
        channel.begin(ObjectIdentifier(stream))
        channel.set(ObjectIdentifier(stream), .wifi)
        XCTAssertEqual(holder(), 0)
        for on in [true, false, true] {
            knob.on = on
            channel.refresh()
            XCTAssertEqual(holder(), on ? UInt64(getpid()) : 0)
        }
    }

    func testAHelperThatIsNotOursGetsNoOrder() {
        let knob = Switch(), channel = channel(knob), stream = NSObject()
        knob.trusted = false
        channel.begin(ObjectIdentifier(stream))
        channel.set(ObjectIdentifier(stream), .wifi)
        XCTAssertEqual(holder(), 0)
        XCTAssertEqual(channel.state, .noHelper)

        var token: Int32 = NOTIFY_TOKEN_INVALID
        notify_register_check(space + ".ready", &token)
        defer { notify_cancel(token) }
        for trusted in [true, false] {
            knob.trusted = trusted
            notify_post(space + ".ready")
            let wanted = trusted ? UInt64(getpid()) : 0
            for _ in 0..<100 where holder() != wanted { usleep(10_000) }
            XCTAssertEqual(holder(), wanted, "a helper that arrives or loses permission during a stream")
        }
    }

    func testOnlyTheBundledRootHelperIsTrusted() {
        XCTAssertFalse(AirRadioHelper.isOurs(1), "what build 253 and 268 helpers publish")
        XCTAssertFalse(AirRadioHelper.isOurs(0))
        XCTAssertFalse(AirRadioHelper.isOurs(UInt64(getpid()) << 8 | 2), "not root, not the helper")
        XCTAssertFalse(AirRadioHelper.isOurs(1 << 8 | 2), "launchd")
        XCTAssertFalse(AirRadioHelper.isOurs(UInt64.max))
    }

    private final class Service: AirRadioService {
        var status: SMAppService.Status
        var afterRegister: SMAppService.Status?
        var refuses = false
        init(_ status: SMAppService.Status) { self.status = status }
        private(set) var registrations = 0
        func register() throws {
            registrations += 1
            if let afterRegister { status = afterRegister }
            if refuses { throw CocoaError(.featureUnsupported) }
        }
        func unregister() async throws {
            if refuses { throw CocoaError(.featureUnsupported) }
            status = .notRegistered
        }
    }

    private final class Helper { var hash: String? = "a" }

    private func access(_ service: Service, old: Bool = false, helper: Helper = Helper()) -> AirRadioAccess {
        let suite = "fluxarc.airradio.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: suite) }
        return AirRadioAccess(
            service: service, oldHelper: { old }, helper: { helper.hash }, defaults: UserDefaults(suiteName: suite)!)
    }

    func testAnUpdatedHelperIsRegisteredAgainOnce() async {
        let service = Service(.notRegistered), helper = Helper()
        service.afterRegister = .enabled
        let access = access(service, helper: helper)
        XCTAssertEqual(access.allow(), .allowed)
        var renewed = await access.renewAfterUpdate()
        XCTAssertNil(renewed, "the same helper stays")
        helper.hash = "b"
        renewed = await access.renewAfterUpdate()
        XCTAssertEqual(renewed, .allowed)
        renewed = await access.renewAfterUpdate()
        XCTAssertNil(renewed)
        XCTAssertEqual(service.registrations, 2)

        helper.hash = "c"
        service.afterRegister = .requiresApproval
        renewed = await access.renewAfterUpdate()
        XCTAssertEqual(renewed, .needsApproval, "the player is asked again")
        renewed = await access.renewAfterUpdate()
        XCTAssertNil(renewed)
    }

    func testAHelperFromBeforeTheFingerprintIsRegisteredAgain() async {
        let service = Service(.enabled)
        service.afterRegister = .enabled
        let renewed = await access(service).renewAfterUpdate()
        XCTAssertEqual(renewed, .allowed)
        XCTAssertEqual(service.registrations, 1)
        let off = await access(Service(.notRegistered)).renewAfterUpdate()
        XCTAssertNil(off, "a helper the player never allowed stays out")
    }

    func testThePermissionTellsAnOldHelperApart() {
        func permission(_ status: SMAppService.Status, _ old: Bool) -> AirRadio.Permission {
            access(Service(status), old: old).permission
        }
        XCTAssertEqual(permission(.notRegistered, true), .oldHelper)
        XCTAssertEqual(permission(.notFound, true), .oldHelper)
        XCTAssertEqual(permission(.notRegistered, false), .off)
        XCTAssertEqual(permission(.notFound, false), .failed)
        XCTAssertEqual(permission(.requiresApproval, true), .needsApproval)
        XCTAssertEqual(permission(.enabled, true), .allowed)
    }

    func testARefusedRegistrationIsNotAnOldHelper() {
        let service = Service(.notRegistered)
        service.refuses = true
        let access = access(service, old: true)
        XCTAssertEqual(access.allow(), .failed)
        XCTAssertEqual(access.permission, .failed, "the refusal stays on screen")
        service.afterRegister = .requiresApproval
        XCTAssertEqual(access.allow(), .needsApproval, "macOS throws while it waits for the user")
        service.status = .enabled
        XCTAssertEqual(access.allow(), .allowed)
    }

    func testRemovingThePermissionTellsWhenItStays() async {
        let service = Service(.enabled)
        service.refuses = true
        let access = access(service)
        let kept = await access.remove()
        XCTAssertEqual(kept, .allowed)
        service.refuses = false
        let gone = await access.remove()
        XCTAssertEqual(gone, .off)
        service.afterRegister = .enabled
        XCTAssertEqual(access.allow(), .allowed, "off then on again")
    }

    func testAFailedRestoreShowsAfterTheHelperIsGone() {
        func state(_ code: UInt64, helper: Bool, radioOn: Bool?, _ routes: [AirRadio.Route] = []) -> AirRadioChannel.State {
            AirRadioChannel.state(answer: code, helper: helper, routes: routes, pid: 42, radioOn: radioOn)
        }
        XCTAssertEqual(state(7, helper: false, radioOn: false), .restoreFailed)
        XCTAssertEqual(state(7, helper: true, radioOn: false, [.wifi]), .restoreFailed)
        XCTAssertEqual(state(7, helper: false, radioOn: true), .noHelper)
        XCTAssertEqual(state(5, helper: true, radioOn: false, [.wifi]), .restoring)
        XCTAssertEqual(state(5, helper: false, radioOn: false), .noHelper)
    }

    func testThePauseFollowsTheRealRoute() {
        func route(_ host: AirRadio.Link, _ outward: AirRadio.Link, _ physical: Set<AirRadio.Link>) -> AirRadio.Route {
            AirRadio.route(host: host, outward: outward, physical: physical)
        }
        let both: Set<AirRadio.Link> = [.wifi, .wired, .other]
        XCTAssertEqual(route(.wired, .wifi, both), .elsewhere, "the PC is on the cable")
        XCTAssertEqual(route(.wifi, .wired, both), .wifi, "the PC is on Wi-Fi")
        XCTAssertEqual(route(.other, .wired, both), .elsewhere, "VPN over the cable")
        XCTAssertEqual(route(.other, .wifi, both), .wifi, "VPN over Wi-Fi")
        XCTAssertEqual(route(.other, .other, both), .unknown, "a VPN that takes every route")
        XCTAssertEqual(route(.other, .other, [.other, .wifi]), .wifi, "Wi-Fi is all there is")
        XCTAssertEqual(route(.other, .other, [.wired]), .elsewhere)
        XCTAssertEqual(route(.other, .other, [.other]), .unknown)
        XCTAssertEqual(route(.other, .other, []), .unknown)
    }

    func testARouteChangeDuringAStreamMovesThePause() {
        let channel = channel(), stream = NSObject(), me = UInt64(getpid())
        channel.begin(ObjectIdentifier(stream))
        for (route, wanted) in [(AirRadio.Route.wifi, me), (.unknown, 0), (.wifi, me), (.elsewhere, 0), (.wifi, me)] {
            channel.set(ObjectIdentifier(stream), route)
            XCTAssertEqual(holder(), wanted, "\(route)")
        }
        channel.end(ObjectIdentifier(stream))
        XCTAssertEqual(holder(), 0)
    }

    func testAPauseIsClaimedOnlyWhenTheHelperSaysSo() {
        func state(_ code: UInt64, pid: UInt64 = 7, helper: Bool = true, routes: [AirRadio.Route] = [.wifi],
                   on: Bool? = true) -> AirRadioChannel.State {
            AirRadioChannel.state(answer: pid << 8 | code, helper: helper, routes: routes, pid: 7, radioOn: on)
        }
        XCTAssertEqual(state(2, on: false), .paused)
        XCTAssertEqual(state(2, on: true), .waiting)
        XCTAssertEqual(state(0, on: false), .waiting, "an off radio alone is no pause")
        XCTAssertEqual(state(2, pid: 8, on: false), .waiting)
        XCTAssertEqual(state(2, helper: false, on: false), .noHelper)
        XCTAssertEqual(state(1, helper: false, routes: []), .noHelper)
        XCTAssertEqual(state(3, on: false), .alreadyOff)
        XCTAssertEqual(state(4, on: nil), .noRadio)
        XCTAssertEqual(state(6), .pauseFailed)
        XCTAssertEqual(state(1, routes: [.elsewhere]), .notNeeded)
        XCTAssertEqual(state(1, routes: [.unknown]), .unknownRoute)
        XCTAssertEqual(state(1, routes: []), .idle)
        XCTAssertEqual(state(5, pid: 0, routes: [], on: false), .restoring)
        XCTAssertEqual(state(7, pid: 0, routes: [], on: false), .restoreFailed)
    }
}
#endif
