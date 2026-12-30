import PunktfunkShared
import XCTest

@testable import PunktfunkKit

final class LanFirstTests: XCTestCase {
    private func at(_ address: String) -> HostEndpoint { HostEndpoint(address: address, port: 9777) }

    func testAKnownLanAddressIsAskedBeforeTheTailnetOne() {
        let order = HostRoute.lanFirst(
            (first: [at("100.100.1.2")], rest: [at("192.168.1.20"), at("vpn.example.com")]))
        XCTAssertEqual(order.first, [at("192.168.1.20"), at("100.100.1.2")])
        XCTAssertEqual(order.rest, [at("vpn.example.com")])
    }

    func testAHostAlreadyOnTheLanIsLeftAsItWas() {
        let order = HostRoute.lanFirst((first: [at("192.168.1.20")], rest: [at("100.100.1.2")]))
        XCTAssertEqual(order.first, [at("192.168.1.20")])
        XCTAssertEqual(order.rest, [at("100.100.1.2")])
    }

    func testAnAddressIsReadWholeBeforeItIsClassed() {
        let wanted: [(String, HostRoute)] = [
            ("fc-game.example.org", .other), ("fd-host.example.org", .other), ("fd-host", .lan),
            ("fd12::1", .lan), ("[fd12::1]", .lan), ("fe80::1%en0", .lan), ("2001:db8::1", .other),
            ("fd7a:115c:a1e0::5", .tailnet), ("[FD7A:115C:A1E0::5]", .tailnet), ("fd7a:115c:a1e0:zz", .other),
            ("::ffff:192.168.1.5", .lan), ("192.168.1.5", .lan), ("172.16.0.1", .lan), ("172.32.0.1", .other),
            ("8.8.8.8", .other), ("192.168.1.x.5", .other), ("100.64.0.1", .tailnet), ("100.128.0.1", .other),
            ("100.64.0.1.example.org", .other), ("10.0.0.0.1", .other),
            ("pc.tail1234.ts.net", .tailnet), ("pc.tail1234.ts.net.", .tailnet), ("ts.net.example.org", .other),
            ("pc.local", .lan), ("pc", .lan),
        ]
        for (address, route) in wanted { XCTAssertEqual(HostRoute.of(address), route, address) }
    }
}
