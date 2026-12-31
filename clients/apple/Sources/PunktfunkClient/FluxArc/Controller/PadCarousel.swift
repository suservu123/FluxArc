#if os(macOS)
import PunktfunkKit
import SwiftUI

// MARK: - PadCarousel
// Carousel of trigger and rumble demos. Links: PadHapticDemo.swift, PadWeapons.swift.
struct PadCarousel<Item: Hashable>: View {
    let title: String
    let items: [Item]
    let selection: Item
    let name: (Item) -> String
    let icon: (Item) -> String
    let select: (Item) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        VStack(spacing: 3) {
            HStack(spacing: 4) {
                arrow("chevron.left", -1).padTestDrop(0)
                ForEach(shown, id: \.item) { slot in
                    Button { pick(slot.item) } label: {
                        Image(systemName: icon(slot.item))
                            .font(.system(size: slot.offset == 0 ? 20 : 14, weight: .semibold))
                            .foregroundStyle(slot.offset == 0 ? Color.primary : Color.secondary)
                            .frame(width: slot.offset == 0 ? 46 : 34, height: slot.offset == 0 ? 46 : 34)
                            .contentShape(Circle())
                            .padGlass(slot.offset == 0)
                    }
                    .buttonStyle(.plain)
                    .opacity(abs(slot.offset) == 2 ? 0.45 : 1)
                    .padTestDrop(slot.offset + shown.count / 2 + 1)
                    .help(name(slot.item))
                    .accessibilityLabel("\(title): \(name(slot.item))")
                    .accessibilityAddTraits(slot.offset == 0 ? .isSelected : [])
                }
                arrow("chevron.right", 1).padTestDrop(shown.count + 1)
            }
            Text(verbatim: "\(title): \(name(selection))")
                .font(.geist(12, .semibold, relativeTo: .caption)).foregroundStyle(.secondary)
                .contentTransition(.opacity)
                .padTestDrop(0)
        }
        .frame(maxWidth: .infinity)
    }

    private var index: Int { items.firstIndex(of: selection) ?? 0 }

    private var shown: [(item: Item, offset: Int)] {
        let count = items.count, side = min(2, (count - 1) / 2)
        return (-side...side).map { (items[((index + $0) % count + count) % count], $0) }
    }

    private func arrow(_ symbol: String, _ step: Int) -> some View {
        Button { pick(items[((index + step) % items.count + items.count) % items.count]) } label: {
            Image(systemName: symbol).frame(width: 24, height: 34).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .accessibilityLabel("\(step < 0 ? "Previous" : "Next") \(title)")
    }

    private func pick(_ item: Item) {
        withAnimation(reduced ? nil : .spring(response: 0.38, dampingFraction: 0.72)) { select(item) }
    }
}

extension View {
    @ViewBuilder func padGlass(_ on: Bool) -> some View {
        if #available(macOS 26, *) {
            glassEffect(on ? .regular.tint(Color.accentColor.opacity(0.45)).interactive() : .regular, in: Circle())
        } else {
            background(Circle().fill(on ? Color.accentColor.opacity(0.35) : .clear))
        }
    }
}

extension PadWeapon {
    var icon: String {
        switch self {
        case .off: "nosign"
        case .bow: "figure.archery"
        case .machineGun: "scope"
        case .shotgun: "burst.fill"
        case .flame: "flame.fill"
        }
    }
}

extension HapticDemo {
    var icon: String {
        switch self {
        case .heartbeat: "heart.fill"
        case .rain: "cloud.rain.fill"
        case .engine: "engine.combustion.fill"
        case .footsteps: "shoeprints.fill"
        case .leftRight: "arrow.left.arrow.right"
        case .sweep, .continuous: "waveform"
        case .bow: "figure.archery"
        case .machineGun: "scope"
        case .shotgun: "burst.fill"
        case .flame: "flame.fill"
        }
    }
}
// End: PadCarousel
#endif
