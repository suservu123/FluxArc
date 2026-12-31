#if os(macOS)
import CryptoKit
import Darwin
import Foundation

// MARK: - SealedStore
// Stores keys sealed by the Secure Enclave.
public struct SealedStore: Sendable {
    public static let shared = SealedStore(
        folder: URL.applicationSupportDirectory.appending(path: "FluxArc/Keys/\(thisMac)"))

    private let folder: URL

    public init(folder: URL) { self.folder = folder }

    public func read(_ name: String) throws -> Data? {
        let file = folder.appending(path: name)
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        let box = try AES.GCM.SealedBox(combined: Data(contentsOf: file))
        return try AES.GCM.open(box, using: key(), authenticating: Data(name.utf8))
    }

    public func write(_ data: Data, _ name: String) throws {
        let box = try AES.GCM.seal(data, using: key(), authenticating: Data(name.utf8))
        guard let sealed = box.combined else { throw CocoaError(.fileWriteUnknown) }
        try save(sealed, folder.appending(path: name), .atomic)
        guard try read(name) == data else { throw CocoaError(.fileWriteUnknown) }
    }

    public func remove(_ name: String) throws {
        let file = folder.appending(path: name)
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
    }

    private func key() throws -> SymmetricKey {
        let file = folder.appending(path: "device.key")
        if !FileManager.default.fileExists(atPath: file.path) {
            let fresh = try SecureEnclave.P256.KeyAgreement.PrivateKey().dataRepresentation
            do { try save(fresh, file, .withoutOverwriting) } catch CocoaError.fileWriteFileExists {}
        }
        let device = try SecureEnclave.P256.KeyAgreement.PrivateKey(dataRepresentation: Data(contentsOf: file))
        return try device.sharedSecretFromKeyAgreement(with: device.publicKey).hkdfDerivedSymmetricKey(
            using: SHA256.self, salt: Data(), sharedInfo: Data("FluxArc keys".utf8), outputByteCount: 32)
    }

    private func save(_ data: Data, _ file: URL, _ options: Data.WritingOptions) throws {
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try data.write(to: file, options: options)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }

    private static var thisMac: String {
        var id = UUID().uuid
        var wait = timespec(tv_sec: 5, tv_nsec: 0)
        let found = withUnsafeMutableBytes(of: &id) {
            gethostuuid($0.bindMemory(to: UInt8.self).baseAddress!, &wait) == 0
        }
        return found ? UUID(uuid: id).uuidString : "mac"
    }
}
// End: SealedStore
#endif
