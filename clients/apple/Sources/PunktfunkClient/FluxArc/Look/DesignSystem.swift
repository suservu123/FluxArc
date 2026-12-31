import PunktfunkKit
import SwiftUI

// MARK: - DS
// Design tokens: colours, radii, backgrounds and cards. Links: HolidayLook.swift, MacAppearance.swift.
enum DS {
    private static let violet = Color(red: 0.40, green: 0.34, blue: 0.95)
    private static let indigo = Color(red: 0.25, green: 0.36, blue: 0.98)
    private static let cyan = Color(red: 0.20, green: 0.72, blue: 0.95)
    private static let pink = Color(red: 0.95, green: 0.32, blue: 0.70)
    private static let ink = Color(red: 0.045, green: 0.047, blue: 0.060)
    private static let inkRaised = Color(red: 0.095, green: 0.095, blue: 0.145)

    static let background = ink
    static let surface = inkRaised
    static let accent = Color(red: 0.62, green: 0.58, blue: 1.0)
    static let accentStrong = violet
    static let accentGradient = LinearGradient(
        colors: [violet, indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let heroGradient = LinearGradient(
        colors: [violet, cyan], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let online = Color(red: 0.19, green: 0.82, blue: 0.35)
    static let hairline = Color.white.opacity(0.08)
    static let hairlineHover = Color.white.opacity(0.18)

    static let radiusCard: CGFloat = 16
    static let radiusControl: CGFloat = 12
    static let space: CGFloat = 8
    static let motion = Animation.smooth(duration: 0.28)
    static let pop = Animation.spring(response: 0.32, dampingFraction: 0.72)

    struct Backdrop: View {
        #if os(macOS)
        let scenery: Bool
        private var theme = ShownTheme()
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        // Link: "clone.accent" is also used in MacAppearance.swift.
        @AppStorage("clone.accent") private var accent = MacAccent.iris

        init(scenery: Bool = true) { self.scenery = scenery }
        #endif
        var body: some View {
            ZStack {
                #if os(macOS)
                theme.base
                if theme.holiday != nil || theme.plain != .oled {
                    RadialGradient(colors: [theme.glow?.top
                                       ?? (Ambience.shared.color ?? accent.color).opacity(theme.plain == .frost ? 0.42 : 0.28), .clear],
                                   center: .topLeading, startRadius: 0, endRadius: 620)
                    RadialGradient(colors: [theme.glow?.bottom ?? DS.cyan.opacity(0.12), .clear],
                                   center: .bottomTrailing, startRadius: 0, endRadius: 530)
                }
                if scenery, let holiday = theme.holiday {
                    HolidayScene(holiday: holiday)
                    if !reduceMotion { HolidayDrift(holiday: holiday) }
                }
                #else
                DS.background
                RadialGradient(
                    colors: [DS.violet.opacity(0.26), .clear],
                    center: .topLeading, startRadius: 0, endRadius: 620)
                RadialGradient(
                    colors: [DS.indigo.opacity(0.14), .clear],
                    center: .bottomTrailing, startRadius: 0, endRadius: 560)
                #endif
            }
            .ignoresSafeArea()
            #if os(macOS)
            .animation(.easeInOut(duration: 0.55), value: theme.plain)
            .animation(.easeInOut(duration: 0.55), value: theme.holiday)
            .animation(.easeInOut(duration: 0.55), value: accent)
            .animation(.easeInOut(duration: 0.7), value: Ambience.shared.color)
            #endif
        }
    }

    struct Card: ViewModifier {
        var hovered = false
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        func body(content: Content) -> some View {
            lift(card(content))
        }

        private func lift(_ view: some View) -> some View {
            view
                .scaleEffect(hovered && !reduceMotion ? 1.02 : 1)
                .offset(y: hovered && !reduceMotion ? -2 : 0)
                .animation(reduceMotion ? nil : DS.pop, value: hovered)
        }

        @ViewBuilder private func card(_ content: Content) -> some View {
            let shape = RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
            if #available(iOS 26, macOS 26, tvOS 26, *) {
                content
                    .glassBackground(shape, interactive: hovered)
                    .overlay(shape.strokeBorder(.white.opacity(hovered ? 0.22 : 0.10), lineWidth: 0.5))
                    .shadow(color: .black.opacity(0.22), radius: hovered ? 16 : 8, y: 5)
            } else {
            content
                .background(
                    shape.fill(
                        LinearGradient(
                            colors: [Color.white.opacity(hovered ? 0.10 : 0.06), Color.white.opacity(0.03)],
                            startPoint: .top, endPoint: .bottom)))
                .overlay(shape.strokeBorder(hovered ? DS.hairlineHover : DS.hairline, lineWidth: 1))
                .shadow(color: .black.opacity(hovered ? 0.45 : 0.25), radius: hovered ? 18 : 10, y: 6)
            }
        }
    }

    struct HeroIcon: View {
        let systemName: String
        var body: some View {
            ZStack {
                Circle().fill(DS.accentGradient).frame(width: 76, height: 76)
                    .shadow(color: DS.violet.opacity(0.35), radius: 18, y: 6)
                Circle().strokeBorder(.white.opacity(0.22), lineWidth: 0.75).frame(width: 76, height: 76)
                Image(systemName: systemName)
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
    }
}

extension View {
    func dsCard(hovered: Bool = false) -> some View { modifier(DS.Card(hovered: hovered)) }
}

extension View {
    func dsFormBackdrop() -> some View {
        #if os(macOS)
        scrollContentBackground(.hidden).dsSheetGlass()
        #else
        scrollContentBackground(.hidden).background(DS.Backdrop())
        #endif
    }
    @ViewBuilder func dsSheetGlass() -> some View {
        #if os(macOS)
        presentationBackground {
            Rectangle().fill(.black.opacity(0.35)).glassBackground(Rectangle()).ignoresSafeArea()
        }
        #else
        self
        #endif
    }

    @ViewBuilder func dsWindowBackdrop() -> some View {
        #if os(macOS)
        if #available(macOS 15, *) {
            containerBackground(for: .window) { DS.Backdrop() }
        } else {
            background(DS.Backdrop())
        }
        #else
        self
        #endif
    }
}

extension View {
    @ViewBuilder func dsSecondaryButton() -> some View {
        if #available(iOS 26, macOS 26, *) { buttonStyle(.glass) } else { buttonStyle(.bordered) }
    }
}
// End: DS
