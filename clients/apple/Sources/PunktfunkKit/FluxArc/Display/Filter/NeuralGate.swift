#if os(macOS)
import CoreVideo
import Foundation
import Metal
import PunktfunkShared
import os

// MARK: - gateLog
// Decides which decoded frame goes through the filter and reloads on a mode change. Links:
// NeuralSettings.swift, NeuralStage.swift, NeuralReading.swift, VideoDecoder.swift.
private let gateLog = ClientLog(category: "neural")

public final class NeuralGate: @unchecked Sendable {
    private let lock = NSLock()
    private var stage: NeuralStage?
    private var settings = NeuralSettings()
    private var device: MTLDevice?
    private var hz = 60.0
    private var fitted = NeuralMode.off
    private var closed = false
    private var hidden = false

    init() {}

    func open(device: MTLDevice, settings: NeuralSettings, hz: Double) {
        lock.withLock {
            self.device = device
            self.settings = settings
            self.hz = hz
        }
    }

    private func stage(width: Int) -> NeuralStage? {
        lock.lock()
        let wanted = settings.mode.fitting(width: width)
        guard wanted != fitted, !closed, let device else {
            defer { lock.unlock() }
            return stage
        }
        let old = stage
        stage = nil
        fitted = wanted
        var settings = settings
        settings.mode = wanted
        let hz = hz
        lock.unlock()
        gateLog.info("\(wanted.rawValue, privacy: .public) for a stream \(width) wide")
        make(settings, on: device, hz: hz, replacing: old)
        return nil
    }

    private func make(_ settings: NeuralSettings, on device: MTLDevice, hz: Double, replacing old: NeuralStage?) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            old?.stop()
            let made = NeuralStage(device: device, settings: settings, hz: hz)
            guard let self else {
                made?.stop()
                return
            }
            let kept = lock.withLock { () -> Bool in
                guard !self.closed, self.fitted == settings.mode else { return false }
                self.stage = made
                return true
            }
            if !kept { made?.stop() }
        }
    }

    func close() {
        let old = lock.withLock { () -> NeuralStage? in
            closed = true
            defer { stage = nil }
            return stage
        }
        old?.stop()
    }

    public func toggle(remembering defaults: UserDefaults = .standard) {
        let mode = lock.withLock { () -> NeuralMode in
            if settings.mode == .off { settings.mode = .auto } else { hidden.toggle() }
            return hidden ? .off : settings.mode
        }
        defaults.set(mode.rawValue, forKey: NeuralSettings.modeKey)
    }

    func pass(_ frame: ReadyFrame, to show: @escaping @Sendable (ReadyFrame) -> Void) {
        guard case .video(let image, let isHDR) = frame.image,
              let stage = stage(width: CVPixelBufferGetWidth(image)) else {
            return show(frame)
        }
        stage.submit(image, isHDR: isHDR, enhance: !lock.withLock { hidden }) { show(frame.showing(.video($0, isHDR: isHDR))) }
    }

    public func reading(over seconds: Double) -> NeuralReading? {
        let (stage, settings, fitted, hidden) = lock.withLock { (stage, settings, fitted, hidden) }
        guard settings.mode != .off else { return nil }
        if hidden {
            _ = stage?.drain()
            return nil
        }
        var reading = NeuralReading(mode: fitted.label, state: "No model")
        if let stage { reading = NeuralReading(stage.drain(), mode: fitted, over: seconds) }
        gateLog.info("\(reading.summary, privacy: .public) · \(reading.detail, privacy: .public)")
        if !settings.debugOverlay { reading.detail = "" }
        return reading
    }
}
// End: gateLog

// MARK: - NeuralReading
// Latency and pass rate of the filter. Links: NeuralStage.swift, NeuralReading.swift,
// NeuralSettings.swift.
extension NeuralReading {
    init(_ report: NeuralStage.Report, mode: NeuralMode, over seconds: Double) {
        self.init(mode: mode.label, state: report.state)
        guard !report.composeMs.isEmpty else { return }
        addedMs = report.composeMs.reduce(0, +) / Double(report.composeMs.count)
        guard report.inferences > 0 else { return }
        let count = Double(report.inferences)
        updates = count / max(seconds, 0.001)
        detail = [
            "\(report.network) \(report.width)×\(report.height)",
            String(format: "AI %.0f ms", report.inferenceMs / count),
            String(format: "blend GPU %.1f ms", report.gpuMs.reduce(0, +) / Double(max(report.gpuMs.count, 1))),
            report.found ? "character" : "full frame",
            report.bypassed > 0 ? "skipped \(report.bypassed)" : nil,
        ].compactMap { $0 }.joined(separator: " · ")
    }
}
// End: NeuralReading

// MARK: - ReadyFrame
// A frame that left the filter. Links: VideoDecoder.swift.
extension ReadyFrame {
    func showing(_ image: ReadyImage) -> ReadyFrame {
        ReadyFrame(ptsNs: ptsNs, receivedNs: receivedNs, decodedNs: decodedNs, image: image, flags: flags,
                   frameIndex: frameIndex, dueMediaTime: dueMediaTime)
    }
}
// End: ReadyFrame
#endif
