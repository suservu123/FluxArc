#if os(macOS)
import CommonCrypto
import CryptoKit
import Foundation
import PunktfunkShared
import Security

// MARK: - MoonlightError
// Errors and app entries of a Moonlight host.
public struct MoonlightError: LocalizedError {
    public enum Kind: Sendable { case refused, unreachable, final }
    public let errorDescription: String?
    public let kind: Kind
    init(_ text: String, _ kind: Kind = .final) { (errorDescription, self.kind) = (text, kind) }
}

public struct MoonlightApp: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String

    public init(id: String, name: String) { (self.id, self.name) = (id, name) }
}
// End: MoonlightError

// MARK: - MoonlightHost
// Talks to Sunshine or Apollo over HTTP. Links: HostRoute.swift, HostAddress.swift.
public struct MoonlightHost: Sendable {
    public let address: String
    let directory: URL
    var answer: (@Sendable (_ path: String, _ query: [(String, String)]) throws -> String)?

    // MARK: - Identity
    // Certificate, keys and requests.
    public init(address: String, directory: URL? = nil) {
        self.address = address
        self.directory = directory ?? FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FluxArc/Moonlight", isDirectory: true)
    }

    private var certPath: String { directory.appendingPathComponent("client.pem").path }
    private var keyPath: String { directory.appendingPathComponent("client.key").path }
    private var serverCertPath: String {
        directory.appendingPathComponent("server-\(address.replacingOccurrences(of: "/", with: "_")).pem").path
    }

    public var isPaired: Bool { FileManager.default.fileExists(atPath: serverCertPath) }

    func makeIdentity() throws {
        let files = FileManager.default
        if files.fileExists(atPath: certPath), files.fileExists(atPath: keyPath) { return }
        try files.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try Self.run("/usr/bin/openssl", ["genrsa", "-out", keyPath, "2048"])
        try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: keyPath)
        try Self.run("/usr/bin/openssl", ["req", "-x509", "-new", "-key", keyPath, "-days", "7300",
                                          "-subj", "/CN=NVIDIA GameStream Client", "-out", certPath])
    }

    func get(_ path: String, _ query: [(String, String)] = [], https: Bool, wait: Int = 10) throws -> String {
        if let answer { return try answer(path, query) }
        var url = URLComponents()
        url.scheme = https ? "https" : "http"
        url.host = address
        url.port = https ? 47984 : 47989
        url.path = "/" + path
        url.queryItems = ([("uniqueid", "0123456789ABCDEF"), ("uuid", UUID().uuidString)] + query)
            .map { URLQueryItem(name: $0.0, value: $0.1) }
        guard let string = url.string else { throw MoonlightError("Not a valid address: \(address)") }
        var args = ["-sS", "--connect-timeout", "5", "--max-time", "\(wait)"]
        if https {
            guard isPaired else { throw MoonlightError("Pair this host first.") }
            let spki = try Self.run("/usr/bin/openssl", ["x509", "-in", serverCertPath, "-pubkey", "-noout"])
            let pin = Self.sha(Self.pemBody(String(decoding: spki, as: UTF8.self))).base64EncodedString()
            args += ["-k", "--pinnedpubkey", "sha256//" + pin, "--cert", certPath, "--key", keyPath]
        }
        let body: String
        do {
            body = String(decoding: try Self.run("/usr/bin/curl", args + [string]), as: UTF8.self)
        } catch let error as MoonlightError where error.kind == .unreachable && needsTailscaleApp {
            throw MoonlightError("Moonlight can't use FluxArc's built-in Tailscale. Open the Tailscale app on this Mac, connect it, then try again.", .unreachable)
        }
        guard body.contains("status_code=\"200\"") else {
            let message = body.components(separatedBy: "status_message=\"").dropFirst().first?
                .components(separatedBy: "\"").first
            throw MoonlightError("The host refused /\(path)" + (message.map { ": " + Self.unescaped($0) } ?? "."), .refused)
        }
        return body
    }
    // End: Identity

    // MARK: - Pairing
    // PIN pairing with the host. Links: HostRoute.swift, HostAddress.swift.
    private var needsTailscaleApp: Bool {
        guard HostRoute.of(address) == .tailnet else { return false }
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return false }
        defer { freeifaddrs(list) }
        return !sequence(first: list, next: { $0?.pointee.ifa_next }).prefix(while: { $0 != nil }).contains { item in
            guard let item = item?.pointee, let address = item.ifa_addr,
                  String(cString: item.ifa_name).hasPrefix("utun") else { return false }
            var text = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(address, socklen_t(address.pointee.sa_len), &text, socklen_t(text.count),
                              nil, 0, NI_NUMERICHOST) == 0 else { return false }
            return HostAddress(String(cString: text)).isTailnet
        }
    }

    public func pair(showPIN: (String) -> Void) throws {
        try makeIdentity()
        let clientPEM = try String(contentsOfFile: certPath, encoding: .utf8)
        let salt = Self.random(16)
        let pin = String(format: "%04d", Int.random(in: 0...9999))
        showPIN(pin)
        let base = [("devicename", "FluxArc"), ("updateState", "1")]
        func step(_ extra: [(String, String)], wait: Int = 30) throws -> String {
            let reply = try get("pair", base + extra, https: false, wait: wait)
            guard Self.values(reply, "paired").first == "1" else { throw MoonlightError("The host refused to pair.") }
            return reply
        }
        let first = try step([("phrase", "getservercert"), ("salt", Self.hex(salt)),
                              ("clientcert", Self.hex(Data(clientPEM.utf8)))], wait: 180)
        guard let plain = Self.values(first, "plaincert").first else {
            throw MoonlightError("The host is already busy pairing.")
        }
        let serverPEM = String(decoding: Self.unhex(plain), as: UTF8.self)
        guard let serverCert = SecCertificateCreateWithData(nil, Self.pemBody(serverPEM) as CFData),
              let serverKey = SecCertificateCopyKey(serverCert) else { throw MoonlightError("Bad host certificate.") }

        let key = Self.sha(salt + Data(pin.utf8)).prefix(16)
        let challenge = Self.random(16)
        let second = try step([("clientchallenge", Self.hex(try Self.aes(challenge, key: key, encrypt: true)))])
        let answer = try Self.aes(
            Self.unhex(Self.values(second, "challengeresponse").first ?? ""), key: key, encrypt: false)
        guard answer.count >= 48 else { throw MoonlightError("The host's answer was too short.") }
        let serverResponse = answer.prefix(32), serverChallenge = Data(answer.dropFirst(32).prefix(16))

        let secret = Self.random(16)
        let hash = Self.sha(serverChallenge + Self.certSignature(clientPEM) + secret)
        let third = try step([("serverchallengeresp", Self.hex(try Self.aes(hash, key: key, encrypt: true)))])
        let pairing = Self.unhex(Self.values(third, "pairingsecret").first ?? "")
        guard pairing.count > 16 else { throw MoonlightError("The host sent no pairing secret.") }
        let serverSecret = Data(pairing.prefix(16)), signature = Data(pairing.dropFirst(16))
        guard SecKeyVerifySignature(serverKey, .rsaSignatureMessagePKCS1v15SHA256,
                                    serverSecret as CFData, signature as CFData, nil)
        else { throw MoonlightError("The host's signature is wrong.") }
        guard Self.sha(challenge + Self.certSignature(serverPEM) + serverSecret) == serverResponse else {
            throw MoonlightError("Wrong PIN.")
        }
        guard let mine = SecKeyCreateSignature(
            try privateKey(), .rsaSignatureMessagePKCS1v15SHA256, secret as CFData, nil) as Data?
        else { throw MoonlightError("Couldn't sign with this Mac's key.") }
        _ = try step([("clientpairingsecret", Self.hex(secret + mine))])
        try serverPEM.write(toFile: serverCertPath, atomically: true, encoding: .utf8)
        do {
            let last = try get("pair", base + [("phrase", "pairchallenge")], https: true)
            guard Self.values(last, "paired").first == "1" else { throw MoonlightError("The host did not confirm.") }
        } catch {
            try? FileManager.default.removeItem(atPath: serverCertPath)
            throw error
        }
    }

    public func unpair() { try? FileManager.default.removeItem(atPath: serverCertPath) }

    private func privateKey() throws -> SecKey {
        let der = Self.pemBody(try String(contentsOfFile: keyPath, encoding: .utf8))
        guard let key = SecKeyCreateWithData(der as CFData, [
            kSecAttrKeyType: kSecAttrKeyTypeRSA, kSecAttrKeyClass: kSecAttrKeyClassPrivate,
        ] as CFDictionary, nil) else { throw MoonlightError("Couldn't read this Mac's key.") }
        return key
    }
    // End: Pairing

    // MARK: - Games
    // List, quit and launch apps.
    public func apps() throws -> [MoonlightApp] {
        Self.apps(in: try get("applist", https: true))
    }

    static func apps(in xml: String) -> [MoonlightApp] {
        values(xml, "App").compactMap { app in
            guard let id = values(app, "ID").first, let name = values(app, "AppTitle").first else { return nil }
            return MoonlightApp(id: id, name: unescaped(name))
        }
    }

    public func quitApp(id: String) throws {
        guard try runningAppID() == id else {
            throw MoonlightError("The host is no longer running that app. Nothing was closed.")
        }
        _ = try get("cancel", https: true, wait: 30)
    }

    public func runningAppID() throws -> String? {
        Self.runningAppID(in: try get("serverinfo", https: true))
    }

    static func runningAppID(in xml: String) -> String? {
        values(xml, "currentgame").first.flatMap { $0 == "0" || $0.isEmpty ? nil : $0 }
    }

    struct Launch {
        let appVersion: String
        let gfeVersion: String
        let codecSupport: Int32
        let sessionURL: String?
        let key: Data
        let keyID: Int32
    }

    func launch(_ app: MoonlightApp, width: Int, height: Int, fps: Int, resuming: Bool = false) throws -> Launch {
        let info = try get("serverinfo", https: true)
        let running = Self.values(info, "currentgame").first ?? "0"
        let key = Self.random(16), keyID = Int32.random(in: 1...Int32.max)
        var query = [("rikey", Self.hex(key)), ("rikeyid", "\(keyID)"), ("localAudioPlayMode", "0"),
                     ("surroundAudioInfo", "196610"), ("gcmap", "0")]
        if running == "0" {
            if resuming { throw MoonlightError("\(app.name) closed on the host while the connection was lost.") }
            query += [("appid", app.id), ("mode", "\(width)x\(height)x\(fps)"),
                      ("additionalStates", "1"), ("sops", "0")]
        } else if running != app.id {
            throw MoonlightError("The host is already running another app. End it first.")
        }
        let launched = try get(running == "0" ? "launch" : "resume", query, https: true, wait: 60)
        return Launch(
            appVersion: Self.values(info, "appversion").first ?? "",
            gfeVersion: Self.values(info, "GfeVersion").first ?? "",
            codecSupport: Int32(Self.values(info, "ServerCodecModeSupport").first ?? "") ?? 1,
            sessionURL: Self.values(launched, "sessionUrl0").first.map(Self.unescaped),
            key: key, keyID: keyID)
    }
    // End: Games

    // MARK: - Parsing and crypto
    // XML, hex, PEM and AES helpers.
    static func values(_ xml: String, _ tag: String) -> [String] {
        xml.components(separatedBy: "<\(tag)>").dropFirst()
            .compactMap { $0.components(separatedBy: "</\(tag)>").first }
    }

    static func unescaped(_ s: String) -> String {
        [("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&apos;", "'"), ("&amp;", "&")]
            .reduce(s) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }

    static func hex(_ d: Data) -> String { d.map { String(format: "%02x", $0) }.joined() }

    static func unhex(_ s: String) -> Data {
        let c = Array(s.utf8)
        return Data(stride(from: 0, to: c.count - 1, by: 2).compactMap {
            UInt8(String(decoding: c[$0...$0 + 1], as: UTF8.self), radix: 16)
        })
    }

    static func random(_ n: Int) -> Data { Data((0..<n).map { _ in UInt8.random(in: 0...255) }) }
    static func sha(_ d: Data) -> Data { Data(SHA256.hash(data: d)) }

    static func pemBody(_ pem: String) -> Data {
        Data(base64Encoded: pem.split(separator: "\n").filter { !$0.hasPrefix("-----") }.joined(),
             options: .ignoreUnknownCharacters) ?? Data()
    }

    static func certSignature(_ pem: String) -> Data { pemBody(pem).suffix(256) }

    static func aes(_ input: Data, key: Data, encrypt: Bool) throws -> Data {
        var out = [UInt8](repeating: 0, count: input.count + 16)
        var n = 0
        let status = input.withUnsafeBytes { i in
            key.withUnsafeBytes { k in
                CCCrypt(CCOperation(encrypt ? kCCEncrypt : kCCDecrypt), CCAlgorithm(kCCAlgorithmAES),
                        CCOptions(kCCOptionECBMode), k.baseAddress, key.count, nil,
                        i.baseAddress, input.count, &out, out.count, &n)
            }
        }
        guard status == kCCSuccess else { throw MoonlightError("Encryption failed.") }
        return Data(out.prefix(n))
    }

    @discardableResult
    static func run(_ tool: String, _ args: [String]) throws -> Data {
        let p = Process(), out = Pipe(), err = Pipe()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        p.standardOutput = out
        p.standardError = err
        try p.run()
        let data = out.fileHandleForReading.readDataToEndOfFile()
        let error = err.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else {
            throw MoonlightError(String(decoding: error, as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines),
                tool.hasSuffix("curl") && [5, 6, 7, 28, 35, 52, 55, 56].contains(p.terminationStatus)
                    ? .unreachable : .final)
        }
        return data
    }
    // End: Parsing and crypto
}
// End: MoonlightHost
#endif
