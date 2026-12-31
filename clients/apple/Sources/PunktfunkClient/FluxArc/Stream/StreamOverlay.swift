#if os(macOS)
import PunktfunkKit
import SwiftUI

// MARK: - StreamOverlay
// Statistics overlay drawn over the stream. Links: StreamReadout.swift, StatsVerbosity.swift.
struct StreamOverlay: View {
    let readout: StreamReadout
    let verbosity: StatsVerbosity
    let leaveHint: String
    var scale = 1.0

    // MARK: - Layout
    // Compact and full layouts.
    var body: some View {
        VStack(alignment: .leading, spacing: 6 * scale) {
            if verbosity == .compact { compact } else { full }
            if !leaveHint.isEmpty {
                Label(leaveHint, systemImage: "rectangle.portrait.and.arrow.right")
                    .font(font(10)).foregroundStyle(.secondary)
            }
        }
        .font(font(12))
        .monospacedDigit()
        .lineLimit(1)
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }

    private func font(_ size: Double, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size * scale, weight: weight)
    }

    @ViewBuilder private var compact: some View {
        HStack(spacing: 8 * scale) {
            headline(codec: readout.codec)
            if !readout.isScaled { Text(megabits(readout.mbps)) }
        }
        HStack(spacing: 10 * scale) {
            HStack(spacing: 4 * scale) {
                syncDot
                Text(readout.screenHz.map { String(format: "VRR %.0f Hz", $0) } ?? "VRR —")
            }
            if readout.isScaled { Text(megabits(readout.mbps)).foregroundStyle(.white) }
            Text("Bitrate \(rateName.lowercased())").foregroundStyle(rateColor)
            temperature.fixedSize()
        }
        .font(font(11)).foregroundStyle(.secondary)
        warnings
    }

    @ViewBuilder private func headline(codec: String) -> some View {
        Text(String(format: "%.0f fps", readout.fps)).fontWeight(.semibold)
        Text(verbatim: "\(readout.width)×\(readout.height)"
            + (readout.isScaled ? " → \(readout.scaledWidth)×\(readout.scaledHeight)" : "")).minimumScaleFactor(0.8)
        if !codec.isEmpty { badge(codec) }
        if readout.isHDR { badge("HDR") }
    }

    private func badge(_ text: String) -> some View {
        Text(verbatim: text).font(font(10, .bold)).foregroundStyle(.black).fixedSize()
            .padding(.horizontal, 5 * scale).padding(.vertical, 1 * scale)
            .background(.yellow, in: RoundedRectangle(cornerRadius: 5 * scale))
    }

    private var full: some View {
        VStack(alignment: .leading, spacing: 7 * scale) {
            HStack(spacing: 8 * scale) { headline(codec: readout.codec.isEmpty ? "" : "\(readout.codec) \(readout.bitDepth)-bit") }
            HStack(spacing: 8 * scale) {
                graph("FPS", String(format: "%.0f", readout.fps), readout.fpsTrace, .cyan) { EmptyView() }
                graph("VRR", readout.screenHz.map { String(format: "%.0f Hz", $0) } ?? "—", readout.hzTrace, .mint) {
                    syncDot
                    Text(syncName).font(font(10)).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 6 * scale) {
                name("Bitrate")
                Text(megabits(readout.mbps)).fontWeight(.semibold)
                Text(rateName).foregroundStyle(rateColor)
                Spacer(minLength: 4)
                temperature
            }
            HStack(spacing: 6 * scale) {
                name("On-screen latency")
                Text(milliseconds(readout.stages.total))
                Spacer(minLength: 4)
                name("Lost")
                Text(String(format: "%.1f%%", readout.lostPercent))
                    .foregroundStyle(readout.lostPercent >= 1 ? .orange : .white)
            }
            warnings
            if verbosity == .detailed { detail }
        }
        .frame(width: 350 * scale)
    }
    // End: Layout

    // MARK: - Frame time
    // Details, warnings and graph. Links: StreamReadout.swift.
    @ViewBuilder private var detail: some View {
        Divider()
        VStack(spacing: 5 * scale) {
            meter("Mac CPU", readout.cpu, readout.cpu.map(percent) ?? "—", .cyan)
            meter("Mac GPU", readout.gpu, readout.gpu.map(percent) ?? "—", .purple)
            meter("Bitrate", readout.linkMbps > 0 ? readout.mbps / readout.linkMbps
                    : readout.targetMbps > 0 ? readout.mbps / readout.targetMbps : nil,
                  bitrateShare, .mint,
                  mark: readout.linkMbps > 0 && readout.targetMbps > 0 ? readout.targetMbps / readout.linkMbps : nil)
        }
        if readout.targetMbps > 0 {
            Text("Target limit \(megabits(readout.targetMbps)) · Link "
                + (readout.linkMbps > 0 ? megabits(readout.linkMbps) : "not measured"))
                .font(font(10)).foregroundStyle(.secondary)
        }
        Divider()
        frameTime
        Divider()
        stack("On-screen latency", note: "(Low latency \(readout.lowLatency.rawValue))", milliseconds(readout.stages.total), readout.latencyParts)
        if let input = readout.input, !readout.inputParts.isEmpty {
            Divider()
            stack("Input latency",
                  input.source.rawValue + String(format: " · %.1f ms to PC", readout.inputParts.reduce(0) { $0 + $1.ms }), readout.inputParts)
        }
        ForEach(readout.facts, id: \.self) {
            Text($0).font(font(10)).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var frameTime: some View {
        let target = String(format: "%.0f fps", readout.streamHz)
        stack("Frame time", String(format: "%.0f fps = %.1f ms", readout.fps, readout.frameMs), readout.frameParts)
        if !readout.limit.isEmpty {
            Text("Limited · " + readout.limit.map { Self.label($0.kind) + String(format: " %.1f", $0.ms) }.joined(separator: " + ")
                + (readout.limit.count > 1 ? String(format: " = %.1f", readout.limit.reduce(0) { $0 + $1.ms }) : "")
                + " ms, \(target)" + String(format: " needs %.1f ms", readout.neededMs))
                .font(font(10)).foregroundStyle(.orange).minimumScaleFactor(0.8)
        } else if readout.isShort {
            Text("Below \(target) · decode and GPU are fast enough").font(font(10)).foregroundStyle(.secondary)
        }
        if readout.workMs > readout.frameMs, !readout.decodesOnGPU {
            Text("Decode runs at the same time, outside the GPU").font(font(10)).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var warnings: some View {
        if let neural = readout.neural {
            HStack(spacing: 6 * scale) {
                name("Filter \(neural.mode)")
                Text(neural.values).foregroundStyle(neural.addedMs == nil ? .orange : .white)
            }
            .font(font(11))
            if !neural.detail.isEmpty {
                Text(neural.detail).font(font(10)).foregroundStyle(.secondary).minimumScaleFactor(0.8)
            }
        }
        ForEach(readout.warnings, id: \.self) {
            Text($0).font(font(11)).foregroundStyle(.orange)
        }
    }

    private func name(_ text: String) -> some View {
        Text(text).foregroundStyle(.secondary)
    }

    private func graph<Tag: View>(
        _ title: String, _ value: String, _ points: [Double], _ color: Color, @ViewBuilder tag: () -> Tag
    ) -> some View {
        VStack(alignment: .leading, spacing: 3 * scale) {
            HStack(spacing: 4 * scale) {
                name(title)
                tag()
                Spacer(minLength: 2)
                Text(value).font(font(15, .semibold))
            }
            Canvas { context, size in
                guard points.count > 1 else { return }
                let top = max(readout.streamHz, points.max() ?? 1) * 1.05
                let floor = min(readout.streamHz / 2, points.min() ?? 0)
                var line = Path()
                for (i, value) in points.enumerated() {
                    let x = size.width * Double(i + StreamReadout.span - points.count) / Double(StreamReadout.span - 1)
                    let y = 1 + (1 - (value - floor) / max(1, top - floor)) * (size.height - 2)
                    if i == 0 { line.move(to: CGPoint(x: x, y: y)) } else { line.addLine(to: CGPoint(x: x, y: y)) }
                }
                var fill = line
                let start = size.width * Double(StreamReadout.span - points.count) / Double(StreamReadout.span - 1)
                fill.addLine(to: CGPoint(x: size.width, y: size.height))
                fill.addLine(to: CGPoint(x: start, y: size.height))
                context.fill(fill, with: .color(color.opacity(0.18)))
                context.stroke(line, with: .color(color), lineWidth: 1.5)
            }
            .frame(height: 30 * scale)
            .accessibilityHidden(true)
        }
        .padding(7 * scale)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9 * scale, style: .continuous))
    }

    private func meter(
        _ title: String, _ share: Double?, _ value: String, _ color: Color, mark: Double? = nil
    ) -> some View {
        HStack(spacing: 8 * scale) {
            name(title).frame(width: 54 * scale, alignment: .leading)
            GeometryReader { room in
                Capsule().fill(.white.opacity(0.14))
                Capsule().fill((share ?? 0) >= 0.9 ? .orange : color)
                    .frame(width: room.size.width * min(1, max(0, share ?? 0)))
                if let mark {
                    Rectangle().fill(.white).frame(width: 2)
                        .offset(x: (room.size.width - 2) * min(1, max(0, mark)))
                }
            }
            .frame(height: 6 * scale)
            Text(value).frame(width: 104 * scale, alignment: .trailing)
        }
        .font(font(11))
        .accessibilityElement(children: .combine)
    }
    // End: Frame time

    // MARK: - Bars
    // Bars, legend and labels. Links: StreamReadout.swift.
    private func stack(_ title: String, note: String = "", _ value: String, _ parts: [StreamReadout.Part]) -> some View {
        VStack(alignment: .leading, spacing: 4 * scale) {
            heading(title, note, value)
            bar(parts).clipShape(RoundedRectangle(cornerRadius: 5 * scale))
            legend(parts)
        }
    }

    private func heading(_ title: String, _ note: String, _ value: String) -> some View {
        HStack(spacing: 5 * scale) {
            Text(title).fontWeight(.semibold)
            if !note.isEmpty { name(note) }
            Spacer()
            Text(value).foregroundStyle(.secondary)
        }
    }

    private func bar(_ parts: [StreamReadout.Part]) -> some View {
        let total = max(0.001, parts.reduce(0) { $0 + $1.ms })
        return GeometryReader { room in
            HStack(spacing: 1) {
                ForEach(parts) { part in
                    let width = max(2, (room.size.width - Double(parts.count - 1)) * part.ms / total)
                    Rectangle().fill(Self.color(part.kind)).frame(width: width)
                        .overlay {
                            if width >= 24 * scale {
                                Text(String(format: "%.1f", part.ms)).font(font(10, .semibold))
                                    .foregroundStyle(part.kind == .free ? .white : .black)
                            }
                        }
                }
            }
        }
        .frame(height: 16 * scale)
    }

    private func legend(_ parts: [StreamReadout.Part]) -> some View {
        HStack(spacing: 9 * scale) {
            ForEach(parts) { part in
                HStack(spacing: 3 * scale) {
                    RoundedRectangle(cornerRadius: 2).fill(Self.color(part.kind))
                        .frame(width: 7 * scale, height: 7 * scale)
                    Text(Self.label(part.kind))
                }
            }
        }
        .font(font(10)).foregroundStyle(.secondary)
    }

    private static func label(_ kind: StreamReadout.Part.Kind) -> String {
        switch kind {
        case .host: "Host"
        case .encode: "Encode"
        case .network: "Network"
        case .hostAndNetwork: "Host + network"
        case .decode: "Decode"
        case .draw: "Draw"
        case .device: "Device"
        case .mac: "Mac"
        case .upscale: "Upscale"
        case .display: "Display"
        case .free: "Free"
        }
    }

    private static func color(_ kind: StreamReadout.Part.Kind) -> Color {
        switch kind {
        case .host: .yellow
        case .encode: .orange
        case .network, .hostAndNetwork: .mint
        case .decode: .cyan
        case .draw: .green
        case .device: .yellow
        case .mac: .cyan
        case .upscale: .purple
        case .display: .pink
        case .free: .white.opacity(0.2)
        }
    }
    // End: Bars

    // MARK: - Indicators
    // Sync, rate, temperature and bitrate.
    private var syncDot: some View {
        Circle().fill(readout.sync == .active ? .green : .gray).frame(width: 6 * scale, height: 6 * scale)
    }

    private var syncName: String {
        switch readout.sync {
        case .active: "Active"
        case .waiting: "Waiting"
        case .off: "Off"
        case .unsupported: "Fixed panel"
        }
    }

    private var rateName: String {
        switch readout.rate {
        case .stable: "Stable"
        case .rising: "Rising"
        case .reducing: "Reducing"
        case .fixed: "Fixed"
        case .retrying: "Retrying"
        }
    }

    private var rateColor: Color {
        switch readout.rate {
        case .stable, .fixed: .mint
        case .rising: .cyan
        case .reducing, .retrying: .orange
        }
    }

    @ViewBuilder private var temperature: some View {
        switch readout.thermal {
        case .serious:
            Label("High temp", systemImage: "thermometer.high").labelStyle(.titleAndIcon).foregroundStyle(.orange)
        case .critical:
            Label("Very high temp", systemImage: "exclamationmark.triangle.fill").labelStyle(.titleAndIcon)
                .fontWeight(.semibold).foregroundStyle(.red)
        default:
            Text("Normal temp").foregroundStyle(.mint)
        }
    }

    private var bitrateShare: String {
        let limit = readout.linkMbps > 0 ? readout.linkMbps : readout.targetMbps
        return limit > 0 ? String(format: "%.0f / %.0f Mb/s", readout.mbps, limit) : megabits(readout.mbps)
    }

    private func percent(_ share: Double) -> String { String(format: "%.0f%%", share * 100) }
    private func milliseconds(_ value: Double) -> String { value > 0 ? String(format: "%.0f ms", value) : "—" }
    private func megabits(_ value: Double) -> String { String(format: value < 10 ? "%.1f Mb/s" : "%.0f Mb/s", value) }
    // End: Indicators
}
// End: StreamOverlay
#endif
