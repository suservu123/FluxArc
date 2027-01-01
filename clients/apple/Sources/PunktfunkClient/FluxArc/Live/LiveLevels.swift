#if os(macOS)
import PunktfunkShared
import PunktfunkKit
import SwiftUI

// MARK: - LiveLevels
// Audio level meters. Links: LiveBroadcaster.swift.
struct LiveLevels: View {
    let showsMic: Bool
    private static let count = 100
    @State private var mic = [Float](repeating: 0, count: count)
    @State private var game = [Float](repeating: 0, count: count)

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if showsMic { graph(String(localized: L10n.appleFluxMic), mic, .cyan) }
            graph(String(localized: L10n.appleFluxGame), game, .purple)
        }
        .onAppear {
            LiveBroadcaster.shared.watchLevels { said, played in
                DispatchQueue.main.async {
                    mic = Array(mic.dropFirst()) + [said]
                    game = Array(game.dropFirst()) + [played]
                }
            }
        }
        .onDisappear { LiveBroadcaster.shared.watchLevels(nil) }
        .accessibilityElement(children: .combine)
    }

    private func graph(_ name: String, _ peaks: [Float], _ tint: Color) -> some View {
        let now = peaks.last ?? 0
        let clipped = peaks.suffix(20).contains { $0 >= 0.99 }
        return VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(verbatim: name)
                Spacer()
                Text(verbatim: clipped ? String(localized: L10n.appleFluxTooLoud) : now > 0.001 ? "\(Int(20 * log10(now))) dB" : "–")
                    .foregroundStyle(clipped ? Color.red : .secondary)
                    .monospacedDigit()
            }
            .font(.caption)
            Canvas { context, size in
                let step = size.width / CGFloat(Self.count)
                for (i, peak) in peaks.enumerated() {
                    let level = CGFloat(max(0, (20 * log10(max(peak, 1e-4)) + 60) / 60))
                    let height = max(1, level * size.height)
                    context.fill(
                        Path(CGRect(x: CGFloat(i) * step, y: (size.height - height) / 2,
                            width: max(1, step - 1), height: height)),
                        with: .color(peak >= 0.99 ? .red : tint))
                }
            }
            .frame(height: 34)
            .background(.black.opacity(0.25), in: RoundedRectangle(cornerRadius: 6))
        }
    }
}
// End: LiveLevels
#endif
