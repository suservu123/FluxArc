#if !os(tvOS)
import SwiftUI

// MARK: - PadStrengthRow
// Strength slider for rumble or triggers.
struct PadStrengthRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                Text("\(Int((value * 100).rounded()))%")
                    .monospacedDigit().foregroundStyle(.secondary)
            }
            Slider(value: $value, in: range) { Text(title) }.labelsHidden()
        }
    }
}
// End: PadStrengthRow
#endif
