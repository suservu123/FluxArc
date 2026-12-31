#if os(macOS)
import Foundation

// MARK: - StreamReadout
// Numbers of the running stream shown in the overlay. Links: NeuralReading.swift, StageMetrics.swift,
// InputDelay.swift, PresentDiagnostics.swift.
public struct StreamReadout: Equatable, Sendable {
    public enum Rate: Equatable, Sendable { case stable, rising, reducing, fixed, retrying }
    public enum Sync: Equatable, Sendable { case off, unsupported, waiting, active }

    public struct Part: Equatable, Sendable, Identifiable {
        public enum Kind: Sendable { case host, encode, network, hostAndNetwork, decode, draw, upscale, display, free, device, mac }
        public let kind: Kind
        public let ms: Double
        public var id: Kind { kind }

        public init(_ kind: Kind, _ ms: Double) {
            self.kind = kind
            self.ms = ms
        }
    }

    public struct Stages: Equatable, Sendable {
        public var host = 0.0, encode = 0.0, network = 0.0, hostAndNetwork = 0.0
        public var decode = 0.0, display = 0.0, total = 0.0

        public init() {}
    }

    public static let span = 60

    public var fps = 0.0
    public var streamHz = 0.0
    public var width = 0, height = 0
    public var scaledWidth = 0, scaledHeight = 0
    public var isHDR = false
    public var codec = ""
    public var bitDepth = 0
    public var decodesOnGPU = false
    public var mbps = 0.0
    public var targetMbps = 0.0
    public var linkMbps = 0.0
    public var rate = Rate.stable
    public var thermal = ProcessInfo.ThermalState.nominal
    public var screenHz: Double?
    public var sync = Sync.waiting
    public var lostPercent = 0.0
    public var gpuMs = 0.0
    public var upscaleMs = 0.0
    public var stages = Stages()
    public var lowLatency = LowLatency.off
    public var input: InputDelay.Reading?
    public var rttMs = 0.0
    public var cpu: Double?
    public var gpu: Double?
    public var facts: [String] = []
    public var neural: NeuralReading?
    public var warnings: [String] = []
    public var fpsTrace: [Double] = []
    public var hzTrace: [Double] = []

    public init() {}

    public var isScaled: Bool { scaledWidth > width && scaledHeight > 0 }
    public var neededMs: Double { streamHz > 0 ? 1000 / streamHz : 0 }
    public var frameMs: Double { fps > 0 ? 1000 / fps : neededMs }

    public var workMs: Double { stages.decode + gpuMs }

    public var frameParts: [Part] {
        [Part(.decode, stages.decode), Part(.draw, max(0, gpuMs - upscaleMs)), Part(.upscale, min(upscaleMs, gpuMs)),
         Part(.free, frameMs - workMs)].filter { $0.ms > 0.05 }
    }

    public var isShort: Bool { fps < streamHz * 0.97 }

    public var limit: [Part] {
        guard isShort else { return [] }
        let shared = frameParts.filter { $0.kind == .draw || $0.kind == .upscale || ($0.kind == .decode && decodesOnGPU) }
        if shared.reduce(0, { $0 + $1.ms }) > neededMs { return shared }
        return stages.decode > neededMs ? [Part(.decode, stages.decode)] : []
    }

    public var inputParts: [Part] {
        guard let input, rttMs > 0 else { return [] }
        return [Part(.device, input.reportMs / 2), Part(.mac, input.macMs), Part(.network, rttMs / 2)].filter { $0.ms > 0.05 }
    }

    public var latencyParts: [Part] {
        let start = stages.host > 0
            ? [Part(.host, max(0, stages.host - stages.encode)), Part(.encode, min(stages.encode, stages.host)),
               Part(.network, stages.network)]
            : [Part(.hostAndNetwork, stages.hostAndNetwork)]
        return (start + [Part(.decode, stages.decode), Part(.display, stages.display)]).filter { $0.ms > 0.05 }
    }

    public static func rate(targets: [Double], automatic: Bool) -> Rate {
        guard automatic else { return .fixed }
        guard let last = targets.last, let first = targets.suffix(4).first, first > 0 else { return .stable }
        if last > first * 1.02 { return .rising }
        return last < first * 0.98 ? .reducing : .stable
    }

    public static func sync(allowed: Bool, panel: PanelInfo?, screenHz: Double?, fps: Double) -> Sync {
        guard allowed else { return .off }
        guard let panel, panel.maxHz > 0 else { return .waiting }
        guard panel.isAdaptive else { return .unsupported }
        guard let screenHz, fps > 0 else { return .waiting }
        return abs(screenHz - fps) <= max(3, fps * 0.1) ? .active : .waiting
    }

    public static func trace(_ old: [Double], adding value: Double) -> [Double] {
        Array(old.suffix(span - 1)) + [value]
    }
}
// End: StreamReadout
#endif
