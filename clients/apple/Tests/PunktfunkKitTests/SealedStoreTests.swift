#if os(macOS)
import XCTest
@testable import PunktfunkKit

final class SealedStoreTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["CI"] == nil, "needs a Secure Enclave")
        folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    }

    override func tearDown() { if let folder { try? FileManager.default.removeItem(at: folder) } }

    func testASecretComesBackAndIsNotInTheFile() throws {
        let secret = Data("the identity of this Mac".utf8)
        XCTAssertNil(try SealedStore(folder: folder).read("a"))
        try SealedStore(folder: folder).write(secret, "a")
        XCTAssertEqual(try SealedStore(folder: folder).read("a"), secret)
        XCTAssertNil(try Data(contentsOf: folder.appending(path: "a")).range(of: secret))
        try SealedStore(folder: folder).remove("a")
        XCTAssertNil(try SealedStore(folder: folder).read("a"))
    }

    func testADamagedOrSwappedFileIsAnErrorAndNotAnAbsentSecret() throws {
        let store = SealedStore(folder: folder)
        try store.write(Data("one".utf8), "a")
        try FileManager.default.copyItem(at: folder.appending(path: "a"), to: folder.appending(path: "b"))
        XCTAssertThrowsError(try store.read("b"))
        try Data("broken".utf8).write(to: folder.appending(path: "a"))
        XCTAssertThrowsError(try store.read("a"))
    }
}
#endif
