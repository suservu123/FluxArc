import CoreMedia
import Darwin
import Foundation
import QuartzCore

final class Loopback: @unchecked Sendable {
    private let samples: [CMSampleBuffer]
    private var receiver: Int32 = -1, sender: Int32 = -1

    init(_ samples: [CMSampleBuffer]) {
        self.samples = samples
        let server = socket(AF_INET, SOCK_STREAM, 0)
        var place = sockaddr_in()
        place.sin_family = sa_family_t(AF_INET)
        place.sin_addr.s_addr = inet_addr("127.0.0.1")
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        receiver = socket(AF_INET, SOCK_STREAM, 0)
        withUnsafeMutablePointer(to: &place) { p in
            p.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                guard bind(server, $0, length) == 0, listen(server, 1) == 0, getsockname(server, $0, &length) == 0,
                      connect(receiver, $0, length) == 0 else { fail("loopback") }
            }
        }
        sender = accept(server, nil, nil)
        close(server)
        guard sender >= 0 else { fail("loopback") }
        var on: Int32 = 1
        setsockopt(sender, IPPROTO_TCP, TCP_NODELAY, &on, 4)
    }

    func send(from start: Double, hz: Double, count: Int) {
        let thread = Thread { [self] in
            for index in 0..<count {
                let wait = start + Double(index) / hz - CACurrentMediaTime()
                if wait > 0 { usleep(UInt32(wait * 1e6)) }
                guard let block = CMSampleBufferGetDataBuffer(samples[index % samples.count]) else { continue }
                let size = CMBlockBufferGetDataLength(block)
                var bytes = [UInt8](repeating: 0, count: size + 4)
                bytes.withUnsafeMutableBytes { raw in
                    raw.storeBytes(of: UInt32(size), as: UInt32.self)
                    CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: size, destination: raw.baseAddress! + 4)
                    var sent = 0
                    while sent < size + 4 {
                        let n = Darwin.send(sender, raw.baseAddress! + sent, size + 4 - sent, 0)
                        guard n > 0 else { return }
                        sent += n
                    }
                }
            }
        }
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    func next(_ index: Int) -> CMSampleBuffer? {
        var size: UInt32 = 0
        guard recv(receiver, &size, 4, MSG_WAITALL) == 4 else { return nil }
        var block: CMBlockBuffer?
        CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: Int(size), blockAllocator: nil,
                                           customBlockSource: nil, offsetToData: 0, dataLength: Int(size),
                                           flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &block)
        var place: UnsafeMutablePointer<CChar>?
        guard let block, CMBlockBufferGetDataPointer(block, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: nil,
                                                     dataPointerOut: &place) == noErr,
              recv(receiver, place, Int(size), MSG_WAITALL) == Int(size) else { return nil }
        var made: CMSampleBuffer?, length = Int(size)
        CMSampleBufferCreateReady(allocator: nil, dataBuffer: block, formatDescription: CMSampleBufferGetFormatDescription(samples[0]),
                                  sampleCount: 1, sampleTimingEntryCount: 0, sampleTimingArray: nil, sampleSizeEntryCount: 1,
                                  sampleSizeArray: &length, sampleBufferOut: &made)
        return made
    }
}
