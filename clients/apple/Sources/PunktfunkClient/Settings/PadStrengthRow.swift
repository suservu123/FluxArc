// One strength multiplier with its percentage, shared by Settings and the toolbar's pad popover.
#if !os(tvOS)
import SwiftUI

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
#endif
