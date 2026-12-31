import Metal

// MARK: - DrawTimer
// GPU time of the draw pass for the overlay.
final class DrawTimer: @unchecked Sendable {
    private static let slots = 16
    private let samples: MTLCounterSampleBuffer
    private let lock = NSLock()
    private var next = 0

    init?(device: MTLDevice) {
        guard device.supportsCounterSampling(.atStageBoundary),
              let set = device.counterSets?.first(where: { $0.name == MTLCommonCounterSet.timestamp.rawValue })
        else { return nil }
        let descriptor = MTLCounterSampleBufferDescriptor()
        descriptor.counterSet = set
        descriptor.storageMode = .shared
        descriptor.sampleCount = 2 * Self.slots
        guard let samples = try? device.makeCounterSampleBuffer(descriptor: descriptor) else { return nil }
        self.samples = samples
    }

    func time(_ pass: MTLRenderPassDescriptor) -> @Sendable () -> Double? {
        let first = lock.withLock {
            defer { next = (next + 1) % Self.slots }
            return 2 * next
        }
        if let attachment = pass.sampleBufferAttachments[0] {
            attachment.sampleBuffer = samples
            attachment.startOfVertexSampleIndex = first
            attachment.endOfVertexSampleIndex = MTLCounterDontSample
            attachment.startOfFragmentSampleIndex = MTLCounterDontSample
            attachment.endOfFragmentSampleIndex = first + 1
        }
        return { [self] in
            guard let data = try? samples.resolveCounterRange(first..<first + 2) else { return nil }
            let stamps = data.withUnsafeBytes { Array($0.bindMemory(to: MTLCounterResultTimestamp.self)) }
            guard stamps.count == 2, stamps[0].timestamp != MTLCounterErrorValue,
                  stamps[1].timestamp != MTLCounterErrorValue, stamps[1].timestamp > stamps[0].timestamp
            else { return nil }
            return Double(stamps[1].timestamp - stamps[0].timestamp) / 1e9
        }
    }
}
// End: DrawTimer
