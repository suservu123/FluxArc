#if os(macOS)
import Foundation
import Network

// MARK: - RTMPPublisher
// RTMP connection to the streaming service. Links: RTMPWire.swift.
final class RTMPPublisher: @unchecked Sendable {
    struct Target: Equatable {
        let host: String
        let port: UInt16
        let tls: Bool
        let app: String
        let tcURL: String

        init?(_ server: String) {
            let text = server.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let url = URLComponents(string: text), let scheme = url.scheme?.lowercased(),
                  scheme == "rtmp" || scheme == "rtmps", let host = url.host, !host.isEmpty
            else { return nil }
            let app = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            guard !app.isEmpty else { return nil }
            tls = scheme == "rtmps"
            self.host = host
            port = UInt16(exactly: url.port ?? (tls ? 443 : 1935)) ?? 1935
            self.app = app
            tcURL = text
        }
    }

    enum Failure: LocalizedError {
        case rejected(String), closed, timedOut
        var errorDescription: String? {
            switch self {
            case .rejected(let why): "The server refused: \(why)"
            case .closed: "The server closed the connection. Check the stream key."
            case .timedOut: "The server did not answer."
            }
        }
    }

    var onState: (@Sendable (Error?) -> Void)?

    private let target: Target
    private let key: String
    private let queue = DispatchQueue(label: "fluxarc.rtmp", qos: .userInitiated)
    private var connection: NWConnection?
    private var reader = RTMPReader()
    private var handshake = Data()
    private var shookHands = false
    private var publishStream: UInt32 = 0
    private var live = false
    private var finished = false
    private let lock = NSLock()
    private var unsent = 0
    var backlog: Int { lock.withLock { unsent } }

    init(target: Target, key: String) {
        self.target = target
        self.key = key.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func start() {
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        let parameters = NWParameters(tls: target.tls ? NWProtocolTLS.Options() : nil, tcp: tcp)
        let connection = NWConnection(
            host: NWEndpoint.Host(target.host), port: NWEndpoint.Port(rawValue: target.port)!,
            using: parameters)
        self.connection = connection
        connection.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                var hello = Data([3])
                hello.append(Data(count: 8))
                hello.append(contentsOf: (0..<1528).map { _ in UInt8.random(in: 0...255) })
                self.write(hello)
                self.receive()
            case .failed(let error): self.finish(error)
            default: break
            }
        }
        connection.start(queue: queue)
        queue.asyncAfter(deadline: .now() + 10) { [weak self] in
            guard let self, !self.live else { return }
            self.finish(Failure.timedOut)
        }
    }

    func stop() {
        queue.async { [self] in
            finished = true
            connection?.cancel()
            connection = nil
        }
    }

    func send(type: UInt8, timestamp: UInt32, payload: Data) {
        queue.async { [self] in
            guard live, !finished else { return }
            let message = RTMPMessage(type: type, stream: publishStream, timestamp: timestamp, payload: payload)
            write(message.chunks(csid: type == 8 ? 4 : type == 9 ? 6 : 5, size: 4096))
        }
    }

    private func write(_ data: Data) {
        lock.withLock { unsent += data.count }
        connection?.send(content: data, completion: .contentProcessed { [weak self] error in
            guard let self else { return }
            self.lock.withLock { self.unsent -= data.count }
            if let error { self.finish(error) }
        })
    }

    private func finish(_ error: Error) {
        guard !finished else { return }
        finished = true
        connection?.cancel()
        connection = nil
        onState?(error)
    }

    private func receive() {
        connection?.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, done, error in
            guard let self, !self.finished else { return }
            if let data, !data.isEmpty {
                do { try self.take(data) } catch { return self.finish(error) }
            }
            if let error { return self.finish(error) }
            if done { return self.finish(Failure.closed) }
            self.receive()
        }
    }

    private func take(_ data: Data) throws {
        var data = data
        if !shookHands {
            handshake.append(data)
            guard handshake.count >= 1 + 1536 + 1536 else { return }
            write(handshake.subdata(in: 1..<1537))
            data = handshake.subdata(in: 3073..<handshake.count)
            shookHands = true
            handshake = Data()
            var size = Data(); size.append(be: UInt32(4096), bytes: 4)
            write(RTMPMessage(type: 1, payload: size).chunks(csid: 2, size: 4096))
            command([.string("connect"), .number(1), .object([
                ("app", .string(target.app)), ("type", .string("nonprivate")),
                ("flashVer", .string("FMLE/3.0 (compatible; FluxArc)")), ("tcUrl", .string(target.tcURL)),
            ])])
        }
        for message in try reader.feed(data) { handle(message) }
    }

    private func command(_ values: [AMF], stream: UInt32 = 0) {
        write(RTMPMessage(type: 20, stream: stream, payload: AMF.encode(values)).chunks(csid: 3, size: 4096))
    }

    private func handle(_ message: RTMPMessage) {
        if message.type == 4, message.payload.count >= 6, message.payload.prefix(2) == Data([0, 6]) {
            var pong = Data([0, 7]); pong.append(message.payload.dropFirst(2).prefix(4))
            write(RTMPMessage(type: 4, payload: pong).chunks(csid: 2, size: 4096))
        }
        guard message.type == 20 else { return }
        let values = AMF.decode(message.payload)
        guard let name = values.first?.string, values.count > 1 else { return }
        let transaction = values[1].number ?? 0
        let info = values.count > 3 ? values[3] : .null
        switch name {
        case "_result" where transaction == 1:
            command([.string("releaseStream"), .number(2), .null, .string(key)])
            command([.string("FCPublish"), .number(3), .null, .string(key)])
            command([.string("createStream"), .number(4), .null])
        case "_result" where transaction == 4:
            publishStream = UInt32(exactly: info.number ?? 1) ?? 1
            command([.string("publish"), .number(5), .null, .string(key), .string("live")], stream: publishStream)
        case "onStatus":
            let code = info["code"]?.string ?? ""
            if code == "NetStream.Publish.Start" {
                live = true
                onState?(nil)
            } else if info["level"]?.string == "error" {
                finish(Failure.rejected(info["description"]?.string ?? code))
            }
        case "_error" where transaction == 1 || transaction == 4:
            finish(Failure.rejected(info["description"]?.string ?? name))
        default: break
        }
    }
}
// End: RTMPPublisher
#endif
