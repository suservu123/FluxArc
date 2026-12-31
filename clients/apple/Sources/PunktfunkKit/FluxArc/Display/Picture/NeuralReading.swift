// MARK: - NeuralReading
// Filter numbers passed to the overlay.
public struct NeuralReading: Equatable, Sendable {
    public var mode: String
    public var state: String
    public var addedMs: Double?
    public var updates: Double?
    public var detail = ""

    public init(mode: String, state: String, addedMs: Double? = nil, updates: Double? = nil, detail: String = "") {
        self.mode = mode
        self.state = state
        self.addedMs = addedMs
        self.updates = updates
        self.detail = detail
    }

    public var values: String {
        guard let addedMs else { return state }
        return String(format: "+%.1f ms", addedMs) + (updates.map { String(format: " · AI %.1f/s", $0) } ?? "")
    }

    public var summary: String { "Filter \(mode) · \(values)" }
}
// End: NeuralReading
