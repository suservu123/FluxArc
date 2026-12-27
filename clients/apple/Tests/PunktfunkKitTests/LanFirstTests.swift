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
}
