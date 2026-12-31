#if os(macOS)
import AppKit
import SwiftUI

// MARK: - FluxLaunchReveal
// Animation shown when the app opens.
@MainActor
struct FluxLaunchReveal: View {
    private static var didShow = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false

    var body: some View {
        ZStack {
            if visible {
                HStack(spacing: 8) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 60, height: 60)
                    Text(verbatim: "FluxArc")
                        .font(.system(size: 29, weight: .semibold, design: .rounded))
                        .tracking(-0.7)
                        .foregroundStyle(.white)
                }
                .padding(.leading, 12)
                .padding(.trailing, 26)
                .padding(.vertical, 10)
                .glassBackground(RoundedRectangle(cornerRadius: 24))
                .overlay {
                    RoundedRectangle(cornerRadius: 24)
                        .strokeBorder(.white.opacity(0.16))
                }
                .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .scale(scale: 0.94)),
                    removal: .opacity))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: reduceMotion) {
            guard !Self.didShow, !reduceMotion else {
                Self.didShow = true
                visible = false
                return
            }
            Self.didShow = true
            withAnimation(.easeOut(duration: 0.2)) { visible = true }
            do {
                try await Task.sleep(for: .milliseconds(850))
            } catch {
                visible = false
                return
            }
            withAnimation(.easeIn(duration: 0.23)) { visible = false }
        }
    }
}
// End: FluxLaunchReveal
#endif
