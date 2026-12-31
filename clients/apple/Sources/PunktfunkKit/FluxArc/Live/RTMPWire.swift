#if os(macOS)
import Foundation

// MARK: - AMF
// RTMP value encoding.
enum AMF {
    case number(Double), bool(Bool), string(String), object([(String, AMF)]), null

    static func encode(_ values: [AMF]) -> Data {
        var out = Data()
        for value in values { value.append(to: &out) }
        return out
    }

    private func append(to out: inout Data) {
        func text(_ s: String) {
            let bytes = Data(s.utf8)
            out.append(be: UInt32(bytes.count), bytes: 2)
            out.append(bytes)
        }
        switch self {
        case .number(let n): out.append(0); out.append(be: n.bitPattern, bytes: 8)
        case .bool(let b): out.append(1); out.append(b ? 1 : 0)
        case .string(let s): out.append(2); text(s)
        case .object(let fields):
            out.append(3)
            for (key, value) in fields { text(key); value.append(to: &out) }
            out.append(contentsOf: [0, 0, 9])
        case .null: out.append(5)
        }
    }

    static func decode(_ data: Data) -> [AMF] {
        let bytes = [UInt8](data)
        var at = 0
        func number(_ count: Int) -> UInt64? {
            guard at + count <= bytes.count else { return nil }
            defer { at += count }
            return bytes[at..<at + count].reduce(0) { $0 << 8 | UInt64($1) }
        }
        func text() -> String? {
            guard let n = number(2).map(Int.init), at + n <= bytes.count else { return nil }
            defer { at += n }
            return String(decoding: bytes[at..<at + n], as: UTF8.self)
        }
        func value(_ depth: Int) -> AMF? {
            guard depth < 8, let marker = number(1) else { return nil }
            switch marker {
            case 0: return number(8).map { .number(Double(bitPattern: $0)) }
            case 1: return number(1).map { .bool($0 != 0) }
            case 2: return text().map { .string($0) }
            case 3, 8:
                if marker == 8 { guard number(4) != nil else { return nil } }
                var fields: [(String, AMF)] = []
                while let key = text() {
                    if key.isEmpty, at < bytes.count, bytes[at] == 9 { at += 1; return .object(fields) }
                    guard let v = value(depth + 1) else { return nil }
                    fields.append((key, v))
                }
                return nil
            case 5, 6: return .null
            default: return nil
            }
        }
        var values: [AMF] = []
        while at < bytes.count, let v = value(0) { values.append(v) }
        return values
    }

    var string: String? { if case .string(let s) = self { s } else { nil } }
    var number: Double? { if case .number(let n) = self { n } else { nil } }
    subscript(_ key: String) -> AMF? {
        if case .object(let fields) = self { fields.first { $0.0 == key }?.1 } else { nil }
    }
}

extension Data {
    mutating func append<T: FixedWidthInteger>(be value: T, bytes: Int) {
        for i in stride(from: bytes - 1, through: 0, by: -1) {
            append(UInt8(truncatingIfNeeded: value >> (8 * i)))
        }
    }
}
// End: AMF

// MARK: - RTMPMessage
// RTMP messages and chunking.
struct RTMPMessage: Equatable {
    var type: UInt8
    var stream: UInt32 = 0
    var timestamp: UInt32 = 0
    var payload: Data

    func chunks(csid: UInt8, size: Int) -> Data {
        var out = Data()
        let extended = timestamp >= 0xFF_FFFF
        out.append(csid)
        out.append(be: extended ? 0xFF_FFFF : timestamp, bytes: 3)
        out.append(be: UInt32(payload.count), bytes: 3)
        out.append(type)
        for i in 0..<4 { out.append(UInt8(truncatingIfNeeded: stream >> (8 * i))) }
        if extended { out.append(be: timestamp, bytes: 4) }
        var at = payload.startIndex
        while at < payload.endIndex {
            if at != payload.startIndex {
                out.append(0xC0 | csid)
                if extended { out.append(be: timestamp, bytes: 4) }
            }
            let end = payload.index(at, offsetBy: size, limitedBy: payload.endIndex) ?? payload.endIndex
            out.append(payload[at..<end])
            at = end
        }
        return out
    }
}
// End: RTMPMessage

// MARK: - RTMPReader
// Parses what the server sends.
struct RTMPReader {
    private struct Stream {
        var type: UInt8 = 0, stream: UInt32 = 0, timestamp: UInt32 = 0, length = 0
        var extended = false
        var payload = Data()
    }

    private var buffer: [UInt8] = []
    private var streams: [Int: Stream] = [:]
    private(set) var chunkSize = 128
    struct Malformed: Error {}

    mutating func feed(_ data: Data) throws -> [RTMPMessage] {
        buffer.append(contentsOf: data)
        var out: [RTMPMessage] = []
        while let message = try step() { if let message { out.append(message) } }
        return out
    }

    private mutating func step() throws -> RTMPMessage?? {
        var at = 0
        func take(_ n: Int) -> ArraySlice<UInt8>? {
            guard at + n <= buffer.count else { return nil }
            defer { at += n }
            return buffer[at..<at + n]
        }
        func be(_ n: Int) -> UInt32? { take(n)?.reduce(0) { $0 << 8 | UInt32($1) } }
        guard let first = be(1) else { return nil }
        let format = first >> 6
        var csid = Int(first & 0x3F)
        if csid == 0 { guard let b = be(1) else { return nil }; csid = Int(b) + 64 }
        else if csid == 1 {
            guard let low = be(1), let high = be(1) else { return nil }
            csid = Int(low) + Int(high) * 256 + 64
        }
        var s = streams[csid] ?? Stream()
        if format < 3 {
            guard let time = be(3) else { return nil }
            if format < 2 {
                guard let length = be(3), let type = be(1) else { return nil }
                s.length = Int(length); s.type = UInt8(type); s.payload = Data()
                if format == 0 {
                    guard let id = take(4) else { return nil }
                    s.stream = id.reversed().reduce(0) { $0 << 8 | UInt32($1) }
                }
            }
            s.extended = time == 0xFF_FFFF
            var value = time
            if s.extended { guard let t = be(4) else { return nil }; value = t }
            s.timestamp = format == 0 ? value : s.timestamp &+ value
        } else if s.extended {
            guard be(4) != nil else { return nil }
        }
        guard s.length <= 1 << 22 else { throw Malformed() }
        guard let part = take(min(chunkSize, s.length - s.payload.count)) else { return nil }
        s.payload.append(contentsOf: part)
        buffer.removeFirst(at)
        guard s.payload.count >= s.length else { streams[csid] = s; return .some(nil) }
        let message = RTMPMessage(type: s.type, stream: s.stream, timestamp: s.timestamp, payload: s.payload)
        s.payload = Data()
        streams[csid] = s
        if message.type == 1, message.payload.count == 4 {
            let size = message.payload.reduce(0) { $0 << 8 | Int($1) }
            guard size > 0 else { throw Malformed() }
            chunkSize = size
        }
        return .some(message)
    }
}
// End: RTMPReader
#endif
