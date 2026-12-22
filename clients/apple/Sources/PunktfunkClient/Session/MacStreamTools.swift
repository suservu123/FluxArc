#if os(macOS)
import SwiftUI
import PunktfunkKit

struct StreamSample {
    let mbps: Double
    let interval: Double?
    let queue: Double?
}

struct StreamTrends: View {
    let samples: [StreamSample]
    var body: some View {
        HStack(spacing: 12) {
            trace("Video", samples.map { $0.mbps }, "Mb/s", .mint)
            trace("Frame gap", samples.map(\.interval), "ms", .cyan)
            trace("Queue p50", samples.map(\.queue), "ms", .orange)
        }
        .padding(.vertical, 5)
    }

    private func trace(_ name: String, _ points: [Double?], _ unit: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
            Text((points.last ?? nil).map { String(format: "%.1f ", $0) + unit } ?? "—")
                .font(.system(size: 11, weight: .semibold, design: .rounded)).monospacedDigit()
            Canvas { context, size in
                let peak = max(1, points.compactMap { $0 }.max() ?? 0)
                var line = Path()
                var connected = false
                for (i, value) in points.enumerated() {
                    guard let value else { connected = false; continue }
                    let x = size.width * Double(i + 30 - points.count) / 29
                    let point = CGPoint(x: x, y: 1 + (1 - value / peak) * (size.height - 2))
                    if connected { line.addLine(to: point) } else { line.move(to: point) }
                    connected = true
                    if i == points.count - 1 {
                        context.fill(Path(ellipseIn: CGRect(x: x - 2, y: point.y - 2, width: 4, height: 4)), with: .color(color))
                    }
                }
                context.stroke(line, with: .color(color), lineWidth: 1.5)
            }.frame(width: 76, height: 22)
        }
    }
}

struct MacStreamTools: View {
    @ObservedObject var model: SessionModel
    let connection: PunktfunkConnection
    @State private var expanded = true
    @State private var hover = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        VStack(spacing: 0) {
            if expanded {
                HStack(spacing: 15) {
                    Button { model.cycleStats() } label: {
                        Label(model.statsVerbosity.label, systemImage: "chart.xyaxis.line")
                    }.help("Cycle statistics")
                    if model.micAvailable {
                        Button { model.toggleMicMute() } label: {
                            Image(systemName: model.micMuted ? "mic.slash.fill" : "mic.fill")
                        }.help(model.micMuted ? "Unmute" : "Mute")
                    }
                    if connection.hostSupportsClipboard && connection.canUseClipboard {
                        Button { model.toggleClipboardSync() } label: {
                            Image(systemName: model.clipboardEnabled ? "clipboard.fill" : "clipboard")
                        }.help(model.clipboardEnabled ? "Stop sharing clipboard" : "Share clipboard")
                    }
                    Divider().frame(height: 17)
                    Button { model.disconnect() } label: {
                        Label("Disconnect", systemImage: "stop.circle.fill").foregroundStyle(.red)
                    }
                }
                .buttonStyle(.plain).padding(.horizontal, 18).padding(.vertical, 12)
                .glassBackground(Capsule()).transition(.opacity)
            }
            Color.clear.frame(width: 240, height: 14).contentShape(Rectangle())
        }
        .onHover { hover = $0; if $0 { expanded = true } }
        .task(id: hover) {
            guard !hover else { return }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { expanded = false }
        }
        .animation(reduced ? nil : .easeOut(duration: 0.16), value: expanded)
    }
}
#endif
