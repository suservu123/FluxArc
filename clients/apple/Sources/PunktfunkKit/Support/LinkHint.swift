/// One plain sentence for why a stream is struggling, from the last second's numbers. It waits for
/// three bad seconds, so a single hiccup says nothing, and for five good ones before it leaves.
public struct LinkHint {
    private var bad = 0
    private var good = 0
    public private(set) var text: String?

    public init() {}

    public mutating func step(lossPct: Double, jitterMs: Double, decodeMs: Double, frameMs: Double) -> String? {
        // Decode first: a Mac that can't keep up also reads as late frames.
        let now: String? = frameMs > 0 && decodeMs > frameMs * 1.5
            ? "This Mac is decoding too slowly. Lower the resolution or frame rate."
            : lossPct >= 2 ? "The network is dropping frames. Move closer to the router or lower the bitrate."
            : jitterMs >= 12 ? "The network is unsteady, so the picture may stutter."
            : nil
        if let now {
            bad += 1; good = 0
            if bad >= 3 { text = now }
        } else {
            good += 1; bad = 0
            if good >= 5 { text = nil }
        }
        return text
    }
}
