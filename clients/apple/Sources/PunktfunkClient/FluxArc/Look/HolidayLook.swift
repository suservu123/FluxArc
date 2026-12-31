#if os(macOS)
import AppKit
import PunktfunkShared
import SwiftUI

// MARK: - Holiday
// Colours and symbols of each holiday. Links: Holiday.swift.
extension Holiday {
    var base: Color {
        switch self {
        case .newYear: Color(red: 0.030, green: 0.036, blue: 0.100)
        case .tetEve: Color(red: 0.150, green: 0.026, blue: 0.034)
        case .tet: Color(red: 0.230, green: 0.024, blue: 0.036)
        case .valentine: Color(red: 0.120, green: 0.030, blue: 0.070)
        case .womensDay: Color(red: 0.110, green: 0.040, blue: 0.120)
        case .whiteDay: Color(red: 0.070, green: 0.090, blue: 0.135)
        case .stPatrick: Color(red: 0.014, green: 0.085, blue: 0.050)
        case .easter: Color(red: 0.070, green: 0.085, blue: 0.150)
        case .songkran: Color(red: 0.016, green: 0.080, blue: 0.130)
        case .hungKings: Color(red: 0.110, green: 0.055, blue: 0.022)
        case .nationalDay: Color(red: 0.170, green: 0.020, blue: 0.024)
        case .mothersDay: Color(red: 0.115, green: 0.045, blue: 0.075)
        case .childrensDay: Color(red: 0.030, green: 0.080, blue: 0.170)
        case .midAutumn: Color(red: 0.040, green: 0.046, blue: 0.130)
        case .diwali: Color(red: 0.085, green: 0.026, blue: 0.110)
        case .halloween: Color(red: 0.050, green: 0.028, blue: 0.075)
        case .muertos: Color(red: 0.095, green: 0.022, blue: 0.085)
        case .thanksgiving: Color(red: 0.115, green: 0.050, blue: 0.022)
        case .christmas: Color(red: 0.018, green: 0.078, blue: 0.056)
        }
    }

    var glow: (top: Color, bottom: Color) {
        switch self {
        case .newYear: (Color(red: 0.440, green: 0.380, blue: 1.000).opacity(0.28), Color(red: 1.000, green: 0.780, blue: 0.340).opacity(0.16))
        case .tetEve: (Color(red: 1.000, green: 0.740, blue: 0.260).opacity(0.24), Color(red: 1.000, green: 0.400, blue: 0.480).opacity(0.18))
        case .tet: (Color(red: 1.000, green: 0.800, blue: 0.280).opacity(0.38), Color(red: 1.000, green: 0.460, blue: 0.560).opacity(0.28))
        case .valentine: (Color(red: 1.000, green: 0.380, blue: 0.600).opacity(0.28), Color(red: 0.720, green: 0.340, blue: 1.000).opacity(0.16))
        case .womensDay: (Color(red: 1.000, green: 0.520, blue: 0.820).opacity(0.28), Color(red: 1.000, green: 0.820, blue: 0.420).opacity(0.16))
        case .whiteDay: (Color(red: 0.800, green: 0.900, blue: 1.000).opacity(0.26), Color(red: 1.000, green: 0.800, blue: 0.880).opacity(0.18))
        case .stPatrick: (Color(red: 0.360, green: 1.000, blue: 0.500).opacity(0.24), Color(red: 1.000, green: 0.820, blue: 0.300).opacity(0.16))
        case .easter: (Color(red: 0.620, green: 0.840, blue: 1.000).opacity(0.28), Color(red: 1.000, green: 0.780, blue: 0.900).opacity(0.2))
        case .songkran: (Color(red: 0.260, green: 0.820, blue: 1.000).opacity(0.3), Color(red: 1.000, green: 0.800, blue: 0.320).opacity(0.2))
        case .hungKings: (Color(red: 1.000, green: 0.720, blue: 0.280).opacity(0.26), Color(red: 1.000, green: 0.400, blue: 0.200).opacity(0.18))
        case .nationalDay: (Color(red: 1.000, green: 0.220, blue: 0.180).opacity(0.3), Color(red: 1.000, green: 0.800, blue: 0.200).opacity(0.14))
        case .mothersDay: (Color(red: 1.000, green: 0.640, blue: 0.700).opacity(0.26), Color(red: 1.000, green: 0.800, blue: 0.560).opacity(0.18))
        case .childrensDay: (Color(red: 0.400, green: 0.760, blue: 1.000).opacity(0.32), Color(red: 1.000, green: 0.840, blue: 0.360).opacity(0.18))
        case .midAutumn: (Color(red: 0.420, green: 0.440, blue: 1.000).opacity(0.24), Color(red: 1.000, green: 0.700, blue: 0.300).opacity(0.24))
        case .diwali: (Color(red: 0.820, green: 0.360, blue: 1.000).opacity(0.26), Color(red: 1.000, green: 0.640, blue: 0.200).opacity(0.28))
        case .halloween: (Color(red: 0.620, green: 0.280, blue: 1.000).opacity(0.26), Color(red: 1.000, green: 0.480, blue: 0.100).opacity(0.24))
        case .muertos: (Color(red: 1.000, green: 0.360, blue: 0.700).opacity(0.26), Color(red: 1.000, green: 0.580, blue: 0.120).opacity(0.24))
        case .thanksgiving: (Color(red: 1.000, green: 0.600, blue: 0.220).opacity(0.26), Color(red: 0.860, green: 0.280, blue: 0.120).opacity(0.2))
        case .christmas: (Color(red: 0.950, green: 0.240, blue: 0.240).opacity(0.22), Color(red: 0.300, green: 0.900, blue: 0.560).opacity(0.14))
        }
    }

    var drift: (glyph: String, color: NSColor, rises: Bool) {
        switch self {
        case .newYear: ("sparkle", NSColor(red: 1, green: 0.86, blue: 0.50, alpha: 1), true)
        case .tetEve, .tet: ("petal", NSColor(red: 1, green: 0.62, blue: 0.70, alpha: 1), false)
        case .valentine: ("heart.fill", NSColor(red: 1, green: 0.48, blue: 0.66, alpha: 1), true)
        case .womensDay: ("petal", NSColor(red: 1, green: 0.66, blue: 0.86, alpha: 1), false)
        case .stPatrick: ("suit.club.fill", NSColor(red: 0.42, green: 0.9, blue: 0.5, alpha: 1), false)
        case .easter: ("petal", NSColor(red: 1, green: 0.84, blue: 0.92, alpha: 1), false)
        case .songkran: ("drop.fill", NSColor(red: 0.56, green: 0.88, blue: 1, alpha: 1), false)
        case .hungKings: ("star.fill", NSColor(red: 1, green: 0.8, blue: 0.34, alpha: 1), true)
        case .mothersDay: ("heart.fill", NSColor(red: 1, green: 0.68, blue: 0.72, alpha: 1), true)
        case .childrensDay: ("circle.fill", NSColor(red: 0.7, green: 0.9, blue: 1, alpha: 1), true)
        case .diwali: ("sparkle", NSColor(red: 1, green: 0.8, blue: 0.36, alpha: 1), true)
        case .muertos: ("petal", NSColor(red: 1, green: 0.6, blue: 0.14, alpha: 1), false)
        case .thanksgiving: ("leaf.fill", NSColor(red: 0.96, green: 0.52, blue: 0.18, alpha: 1), false)
        case .whiteDay: ("heart.fill", NSColor(red: 0.94, green: 0.97, blue: 1, alpha: 1), false)
        case .nationalDay: ("star.fill", NSColor(red: 1, green: 0.84, blue: 0.24, alpha: 1), true)
        case .midAutumn: ("circle.fill", NSColor(red: 1, green: 0.78, blue: 0.40, alpha: 1), true)
        case .halloween: ("circle.fill", NSColor(red: 1, green: 0.52, blue: 0.16, alpha: 1), true)
        case .christmas: ("circle.fill", .white, false)
        }
    }
}
// End: Holiday

// MARK: - HolidayClock
// Re-checks the date at midnight. Links: Holiday.swift.
@MainActor @Observable final class HolidayClock {
    static let shared = HolidayClock()
    private(set) var today: Holiday?
    private(set) var lunar = (month: 0, day: 0)
    private(set) var lastDay = 30

    private init() {
        refresh()
        for name in [NSNotification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { HolidayClock.shared.refresh() }
            }
        }
    }

    private func refresh() {
        let now = Date()
        today = Holiday.on(now)
        lunar = Holiday.lunar(now)
        lastDay = Holiday.lastDayBeforeTet(from: now)
    }
}
// End: HolidayClock

// MARK: - ShownTheme
// The theme currently on screen. Links: MacAppearance.swift, Holiday.swift.
@MainActor struct ShownTheme: DynamicProperty {
    static let none = "None"
    // Link: "clone.theme" is also used in MacAppearance.swift.
    @AppStorage("clone.theme") private var picked = MacTheme.midnight
    // Link: "fluxarc.holiday" is also used in MacAppearance.swift.
    @AppStorage("fluxarc.holiday") private var choice = Self.none
    // Link: "fluxarc.holidayAuto" is also used in MacAppearance.swift.
    @AppStorage("fluxarc.holidayAuto") private var auto = true

    var plain: MacTheme { picked }
    var holiday: Holiday? { Holiday(rawValue: choice) ?? (auto ? HolidayClock.shared.today : nil) }
    var base: Color { holiday?.base ?? picked.base }
    var glow: (top: Color, bottom: Color)? { holiday?.glow ?? picked.glow }
}
// End: ShownTheme

// MARK: - HolidayScene
// Drawing of the holiday scenes, first set. Links: Holiday.swift.
struct HolidayScene: View {
    let holiday: Holiday
    var frozen: Double?
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.controlActiveState) private var active

    // MARK: - Canvas
    // Animation loop and dispatch.
    var body: some View {
        GeometryReader { room in
            let fit = min(1.25, max(0.7, room.size.width / 1100))
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: frozen != nil || reduced || active == .inactive)) { clock in
                Canvas { context, size in
                    context.translateBy(x: size.width, y: size.height)
                    context.scaleBy(x: fit, y: fit)
                    draw(context, size.width / fit, frozen ?? (reduced ? 1.2 : clock.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)))
                }
            }
            .frame(width: room.size.width, height: min(room.size.height, 400 * fit))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
        .clipped()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    func draw(_ c: GraphicsContext, _ wide: Double, _ t: Double) {
        switch holiday {
        case .newYear:
            burst(c, CGPoint(x: -250, y: -275), 110, 22, .yellow, t / 3.6)
            burst(c, CGPoint(x: -90, y: -215), 74, 16, .cyan, t / 3.6 + 0.36)
            burst(c, CGPoint(x: -430, y: -225), 66, 14, .pink, t / 3.6 + 0.68)
            burst(c, CGPoint(x: -620, y: -250), 58, 14, .green, t / 3.6 + 0.18)
            skyline(c, wide, t)
            let year = Calendar(identifier: .gregorian).component(.year, from: Date().addingTimeInterval(5 * 86400))
            c.draw(c.resolve(Text(verbatim: "\(year)").font(.system(size: 62, weight: .heavy, design: .rounded))
                .foregroundStyle(LinearGradient(colors: [.white, .yellow], startPoint: .top, endPoint: .bottom))), at: CGPoint(x: -250, y: -128))
            for (n, x) in [-90.0, -140, -195, -300, -350, -410].enumerated() {
                let shirt: Color = [.pink, .cyan, .orange, .mint, .purple, .yellow][n]
                person(c, CGPoint(x: x, y: -6 - 5 * abs(sin(t * 3 + Double(n)))), 58, shirt, t, dress: n % 2 == 0, left: n % 3 == 0, arm: 2.6 + 0.3 * sin(t * 4 + Double(n)))
            }
        case .tetEve:
            ground(c, Color(red: 0.21, green: 0.09, blue: 0.06), 44)
            house(c, CGPoint(x: -690, y: -40), 150)
            flag(c, CGPoint(x: -790, y: -34), 150, 62, t)
            blossom(c, t)
            almanac(c, CGPoint(x: -415, y: -285), t, eve: true)
            stove(c, CGPoint(x: -540, y: -30), 46, t)
            person(c, CGPoint(x: -596, y: -26), 72, Color(red: 0.62, green: 0.30, blue: 0.62), t, dress: true, arm: 1.1 + 0.15 * sin(t * 2))
            for (x, y) in [(-478.0, -30.0), (-448, -30), (-463, -54)] { cake(c, CGPoint(x: x, y: y), 24) }
            for n in 0..<4 {
                let x = -wide - 40 + (t * 46 + Double(n) * 62).truncatingRemainder(dividingBy: wide + 120)
                person(c, CGPoint(x: x, y: -8), 50, [.red, .yellow, .orange, .pink][n], t + Double(n) * 0.4, walks: true, dress: n == 3, child: true, arm: 2.2) { hand in
                    if n % 2 == 0 { balloon(hand, n == 0 ? .red : .yellow, t) }
                }
            }
        case .tet: tet(c, wide, t)
        case .womensDay: womensDay(c, t)
        case .stPatrick: stPatrick(c, t)
        case .easter: easter(c, wide, t)
        case .songkran: songkran(c, t)
        case .hungKings: hungKings(c, wide, t)
        case .mothersDay: mothersDay(c, t)
        case .childrensDay: childrensDay(c, wide, t)
        case .diwali: diwali(c, t)
        case .muertos: muertos(c, wide, t)
        case .thanksgiving: thanksgiving(c, t)
        case .valentine: couple(c, t, rose: Color(red: 0.90, green: 0.12, blue: 0.24), heart: .pink, white: false)
        case .whiteDay:
            couple(c, t, rose: Color(red: 0.95, green: 0.96, blue: 1), heart: .white, white: true)
            flag(c, CGPoint(x: -500, y: -20), 150, 60, t, .japan)
        case .nationalDay:
            let wave = sin(t * 1.3)
            for n in 0..<12 {
                let a = Double(n) / 12 * 2 * .pi + t * 0.08
                var ray = Path(); ray.move(to: CGPoint(x: -165, y: -185))
                ray.addLine(to: CGPoint(x: -165 + cos(a - 0.10) * 330, y: -185 + sin(a - 0.10) * 330))
                ray.addLine(to: CGPoint(x: -165 + cos(a + 0.10) * 330, y: -185 + sin(a + 0.10) * 330))
                ray.closeSubpath()
                c.fill(ray, with: .radialGradient(Gradient(colors: [.yellow.opacity(0.13 + 0.03 * wave), .clear]),
                                                 center: CGPoint(x: -165, y: -185), startRadius: 60, endRadius: 320))
            }
            symbol(c, "star.fill", CGPoint(x: -165, y: -185), 170, .yellow, 0.46 + 0.10 * wave, 0, 1 + 0.02 * wave)
            ground(c, Color(red: 0.24, green: 0.03, blue: 0.03), 34)
            for (x, h) in [(-640.0, 170.0), (-470, 210), (-330, 150)] { flag(c, CGPoint(x: x, y: -22), h, h * 0.42, t + x) }
            for (n, x) in [-590.0, -545, -415, -375, -275, -225, -85, -40].enumerated() {
                person(c, CGPoint(x: x, y: -8 - 3 * abs(sin(t * 2.4 + Double(n)))), n % 3 == 2 ? 48 : 66, [.white, .yellow, .red, .mint][n % 4], t, dress: n % 2 == 1, child: n % 3 == 2, left: n % 2 == 1, arm: 2.4 + 0.2 * sin(t * 3 + Double(n))) { hand in
                    flag(hand, .zero, 26, 20, t * 1.6 + Double(n))
                }
            }
        case .midAutumn:
            moon(c, CGPoint(x: -150, y: -220), 92, Color(red: 1, green: 0.88, blue: 0.62), 1 + 0.08 * sin(t * 0.9))
            for (n, x) in [-330.0, -430, -540, -650].enumerated() { lantern(c, CGPoint(x: x, y: -235 + Double(n % 2) * 46), n % 2 == 0 ? 26 : 20, t + Double(n) * 1.7) }
            ground(c, Color(red: 0.045, green: 0.075, blue: 0.10), 44)
            house(c, CGPoint(x: -700, y: -40), 130)
            flag(c, CGPoint(x: -790, y: -34), 140, 58, t)
            table(c, CGPoint(x: -140, y: -26))
            for n in 0..<4 {
                let x = -wide - 40 + (t * 26 + Double(n) * 74).truncatingRemainder(dividingBy: wide + 120)
                person(c, CGPoint(x: x, y: -8), 52, [.orange, .cyan, .pink, .yellow][n], t * 0.7 + Double(n) * 0.5, walks: true, dress: n % 2 == 1, child: true, arm: 1.9) { hand in
                    var rod = Path(); rod.move(to: .zero); rod.addLine(to: CGPoint(x: 18, y: -16)); rod.addLine(to: CGPoint(x: 18, y: -4))
                    hand.stroke(rod, with: .color(.brown), lineWidth: 1.6)
                    glow(hand, CGPoint(x: 18, y: 7), 26, n % 2 == 0 ? .yellow : .red)
                    hand.fill(star(CGPoint(x: 18, y: 7), 12), with: .color(n % 2 == 0 ? .yellow : Color(red: 1, green: 0.35, blue: 0.3)))
                }
            }
        case .halloween:
            moon(c, CGPoint(x: -160, y: -235), 86, Color(red: 1, green: 0.60, blue: 0.24), 1 + 0.06 * sin(t * 0.8))
            for (n, bird) in [(30.0, 285.0, 34.0), (46, 235, 44), (24, 200, 24), (38, 330, 28)].enumerated() {
                let way = (t * bird.0 + Double(n) * 190).truncatingRemainder(dividingBy: wide + 120)
                bat(c, CGPoint(x: 60 - way, y: -bird.1 + sin(t * 1.4 + Double(n) * 2) * 12), bird.2, 0.62 + 0.38 * abs(sin(t * 5 + Double(n))))
            }
            ground(c, Color(red: 0.085, green: 0.045, blue: 0.125), 46)
            house(c, CGPoint(x: -640, y: -40), 170, haunted: true, light: 0.6 + 0.4 * sin(t * 3.1) * sin(t * 1.7))
            for (x, r, n) in [(-60.0, 36.0, 0.0), (-128, 25, 1.4), (-480, 22, 2.2), (-745, 26, 3.0)] { pumpkin(c, CGPoint(x: x, y: -20 - r * 0.6), r, t + n) }
            ghost(c, CGPoint(x: -300 + 60 * sin(t * 0.5), y: -205 + 10 * sin(t * 1.6)), 46, 0.55)
            for n in 0..<4 {
                let x = -wide - 40 + (t * 24 + Double(n) * 82).truncatingRemainder(dividingBy: wide + 120), foot = CGPoint(x: x, y: -8)
                if n == 1 { ghost(c, CGPoint(x: x, y: -34 - 3 * abs(sin(t * 4))), 50, 0.95); continue }
                person(c, foot, 56, [Color(red: 0.55, green: 0.28, blue: 0.85), .white, Color(red: 0.25, green: 0.65, blue: 0.30), Color(red: 0.75, green: 0.10, blue: 0.16)][n],
                       t * 0.7 + Double(n), walks: true, dress: n != 2, child: true, hat: n == 2 ? nil : Color(red: 0.20, green: 0.09, blue: 0.32), arm: 1.0) { hand in
                    pumpkin(hand, CGPoint(x: 0, y: 9), 8, t)
                }
            }
        case .christmas:
            sleigh(c, CGPoint(x: 160 - (t * 48).truncatingRemainder(dividingBy: wide + 400), y: -315 + 10 * sin(t * 1.1)), t)
            ground(c, Color(red: 0.66, green: 0.76, blue: 0.80).opacity(0.55), 46)
            house(c, CGPoint(x: -650, y: -40), 150, snow: true)
            for (x, h) in [(-80.0, 215.0), (-190, 160), (-285, 118), (-800, 130)] { pine(c, x, h, t) }
            snowman(c, CGPoint(x: -420, y: -20), 30, t)
            for (x, w, a, b) in [(-40.0, 30.0, Color.red, Color.yellow), (-118, 24, .blue, .white), (-146, 19, .purple, .yellow), (-232, 22, .red, .white)] { gift(c, CGPoint(x: x, y: -10), w, a, b) }
            person(c, CGPoint(x: -478, y: -14), 50, .red, t, child: true, hat: .red, arm: 1.7 + 0.5 * sin(t * 3))
            person(c, CGPoint(x: -360, y: -14), 46, .cyan, t, dress: true, child: true, left: true, hat: .green, arm: 1.7 + 0.5 * sin(t * 3 + 1))
        }
    }
    // End: Canvas

    // MARK: - Objects
    // People, houses, gifts, snow, lanterns and other shapes.
    func couple(_ c: GraphicsContext, _ t: Double, rose tint: Color, heart: Color, white: Bool) {
        symbol(c, "heart.fill", CGPoint(x: -140, y: -205), 190, heart, white ? 0.13 : 0.20, -12, beat(t))
        symbol(c, "heart.fill", CGPoint(x: -300, y: -270), 60, heart, white ? 0.16 : 0.24, 10, beat(t + 0.35))
        ground(c, white ? Color(red: 0.62, green: 0.70, blue: 0.82).opacity(0.40) : Color(red: 0.22, green: 0.05, blue: 0.11), 40)
        for (n, f) in [(-34.0, 112.0), (-78, 146), (-122, 104), (-166, 132), (-212, 92), (-566, 84), (-604, 112), (-642, 78)].enumerated() {
            rose(c, CGPoint(x: f.0, y: -16), f.1, tint, 5 * sin(t * 1.1 + Double(n) * 0.8))
        }
        let offer = 0.5 + 0.5 * sin(t * 0.9), giver = -430.0, taker = -352.0
        person(c, CGPoint(x: white ? taker : giver, y: -14), 104, Color(red: 0.24, green: 0.40, blue: 0.78), t, left: white, arm: white ? 1.0 : 0.9 + 0.6 * offer) { hand in
            if !white { bouquet(hand, tint) }
        }
        person(c, CGPoint(x: white ? giver : taker, y: -14 - 2 * abs(sin(t * 1.8))), 96, white ? Color(red: 0.96, green: 0.76, blue: 0.86) : Color(red: 0.98, green: 0.42, blue: 0.58), t,
               dress: true, left: !white, arm: white ? 0.9 + 0.6 * offer : 1.0 + 0.3 * offer) { hand in
            if white { gift(hand, CGPoint(x: 4, y: 8), 22, .white, Color(red: 1, green: 0.55, blue: 0.70)) }
        }
        for n in 0..<3 {
            let p = (t * 0.28 + Double(n) / 3).truncatingRemainder(dividingBy: 1)
            symbol(c, "heart.fill", CGPoint(x: -391 + 14 * sin(t * 1.5 + Double(n) * 2), y: -118 - 95 * p), 20, heart, sin(p * .pi) * 0.9, 0, 0.6 + 0.6 * p)
        }
    }

    func person(_ still: GraphicsContext, _ foot: CGPoint, _ h: Double, _ shirt: Color, _ t: Double, walks: Bool = false, dress: Bool = false,
                        child: Bool = false, left: Bool = false, hat: Color? = nil, arm: Double = 0.4, hold: (GraphicsContext) -> Void = { _ in }) {
        var c = still
        c.translateBy(x: foot.x, y: foot.y - (walks ? abs(sin(t * 6)) * h * 0.05 : 0))
        c.scaleBy(x: left ? -h : h, y: h)
        let skin = Color(red: 0.98, green: 0.78, blue: 0.62), dark = Color(red: 0.16, green: 0.10, blue: 0.12), cloth = Color(red: 0.20, green: 0.22, blue: 0.34)
        func limb(_ from: CGPoint, _ angle: Double, _ length: Double, _ color: Color, _ width: Double) -> CGPoint {
            let to = CGPoint(x: from.x + sin(angle) * length, y: from.y + cos(angle) * length)
            var path = Path(); path.move(to: from); path.addLine(to: to)
            c.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
            return to
        }
        let swing = walks ? sin(t * 6) * 0.6 : 0.12, r = child ? 0.17 : 0.12, neck = -0.72
        let head = CGPoint(x: 0.01, y: neck - r * 0.85)
        for side in [swing, -swing] { _ = limb(CGPoint(x: 0, y: -0.40), side, 0.36, dress ? skin : cloth, 0.085) }
        _ = limb(CGPoint(x: -0.05, y: -0.66), walks ? -swing : -0.35, 0.27, skin, 0.06)
        if dress {
            c.fill(Path(roundedRect: CGRect(x: head.x - r * 1.08, y: head.y - r * 0.4, width: r * 1.7, height: r * 2.2), cornerRadius: r * 0.7), with: .color(dark))
            var gown = Path(); gown.move(to: CGPoint(x: -0.09, y: neck)); gown.addLine(to: CGPoint(x: 0.09, y: neck))
            gown.addLine(to: CGPoint(x: 0.20, y: -0.24)); gown.addQuadCurve(to: CGPoint(x: -0.20, y: -0.24), control: CGPoint(x: 0, y: -0.18)); gown.closeSubpath()
            c.fill(gown, with: .color(shirt))
        } else {
            c.fill(Path(roundedRect: CGRect(x: -0.11, y: neck, width: 0.22, height: 0.36), cornerRadius: 0.07), with: .color(shirt))
        }
        c.fill(Path(ellipseIn: CGRect(x: head.x - r, y: head.y - r, width: r * 2, height: r * 2)), with: .color(skin))
        var hair = Path(); hair.addArc(center: head, radius: r * 1.06, startAngle: .degrees(165), endAngle: .degrees(335), clockwise: false); hair.closeSubpath()
        c.fill(hair, with: .color(dark))
        c.fill(Path(ellipseIn: CGRect(x: head.x + r * 0.38, y: head.y + r * 0.02, width: r * 0.2, height: r * 0.26)), with: .color(dark))
        c.fill(Path(ellipseIn: CGRect(x: head.x + r * 0.10, y: head.y + r * 0.32, width: r * 0.34, height: r * 0.22)), with: .color(.pink.opacity(0.6)))
        if let hat {
            var cone = Path(); cone.move(to: CGPoint(x: head.x - r * 0.95, y: head.y - r * 0.55)); cone.addLine(to: CGPoint(x: head.x + r * 0.95, y: head.y - r * 0.55))
            cone.addLine(to: CGPoint(x: head.x - r * 0.5, y: head.y - r * 2.6)); cone.closeSubpath()
            c.fill(cone, with: .color(hat))
            c.fill(Path(roundedRect: CGRect(x: head.x - r * 1.25, y: head.y - r * 0.72, width: r * 2.5, height: r * 0.34), cornerRadius: r * 0.17), with: .color(holiday == .christmas ? .white : hat))
        }
        let hand = limb(CGPoint(x: 0.05, y: -0.66), arm, 0.29, shirt, 0.07)
        c.fill(Path(ellipseIn: CGRect(x: hand.x - 0.04, y: hand.y - 0.04, width: 0.08, height: 0.08)), with: .color(skin))
        var held = c
        held.translateBy(x: hand.x, y: hand.y)
        held.scaleBy(x: 1 / h, y: 1 / h)
        hold(held)
    }

    func glow(_ c: GraphicsContext, _ at: CGPoint, _ r: Double, _ color: Color, _ alpha: Double = 0.5) {
        c.fill(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)),
               with: .radialGradient(Gradient(colors: [color.opacity(alpha), .clear]), center: at, startRadius: 0, endRadius: r))
    }

    func star(_ at: CGPoint, _ r: Double) -> Path {
        var path = Path()
        for n in 0..<10 {
            let a = Double(n) * .pi / 5 - .pi / 2, far = n % 2 == 0 ? r : r * 0.42, p = CGPoint(x: at.x + cos(a) * far, y: at.y + sin(a) * far)
            if n == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }

    func ground(_ c: GraphicsContext, _ color: Color, _ height: Double) {
        var path = Path(); path.move(to: CGPoint(x: 20, y: 20)); path.addLine(to: CGPoint(x: 20, y: -height))
        path.addCurve(to: CGPoint(x: -520, y: -height * 0.72), control1: CGPoint(x: -180, y: -height * 1.3), control2: CGPoint(x: -340, y: -height * 0.5))
        path.addCurve(to: CGPoint(x: -4000, y: -height * 0.5), control1: CGPoint(x: -900, y: -height * 1.1), control2: CGPoint(x: -1500, y: -height * 0.3))
        path.addLine(to: CGPoint(x: -4000, y: 20)); path.closeSubpath()
        c.fill(path, with: .linearGradient(Gradient(colors: [color, color.opacity(0.35)]), startPoint: CGPoint(x: 0, y: -height), endPoint: .zero))
    }

    func house(_ c: GraphicsContext, _ at: CGPoint, _ w: Double, haunted: Bool = false, snow: Bool = false, light: Double = 0.9) {
        let wall = haunted ? Color(red: 0.14, green: 0.08, blue: 0.20) : Color(red: 0.44, green: 0.26, blue: 0.17), top = at.y - w * 0.42
        let lamp = Color(red: 1, green: 0.78, blue: 0.36)
        c.fill(Path(CGRect(x: at.x - w * 0.42, y: top, width: w * 0.84, height: w * 0.46)), with: .color(wall))
        if haunted {
            c.fill(Path(CGRect(x: at.x + w * 0.12, y: top - w * 0.42, width: w * 0.24, height: w * 0.44)), with: .color(wall))
            var spire = Path(); spire.move(to: CGPoint(x: at.x + w * 0.06, y: top - w * 0.40)); spire.addLine(to: CGPoint(x: at.x + w * 0.42, y: top - w * 0.40))
            spire.addLine(to: CGPoint(x: at.x + w * 0.24, y: top - w * 0.78)); spire.closeSubpath()
            c.fill(spire, with: .color(Color(red: 0.24, green: 0.12, blue: 0.34)))
            c.fill(Path(ellipseIn: CGRect(x: at.x + w * 0.19, y: top - w * 0.32, width: w * 0.10, height: w * 0.14)), with: .color(lamp.opacity(light)))
        }
        func roof(_ lift: Double, _ color: Color) {
            var path = Path(); path.move(to: CGPoint(x: at.x - w * 0.56, y: top + w * 0.02 - lift))
            path.addQuadCurve(to: CGPoint(x: at.x - w * 0.24, y: top - w * 0.28 - lift), control: CGPoint(x: at.x - w * 0.34, y: top - w * 0.06 - lift))
            path.addLine(to: CGPoint(x: at.x + w * 0.24, y: top - w * 0.28 - lift))
            path.addQuadCurve(to: CGPoint(x: at.x + w * 0.56, y: top + w * 0.02 - lift), control: CGPoint(x: at.x + w * 0.34, y: top - w * 0.06 - lift))
            path.closeSubpath()
            c.fill(path, with: .color(color))
        }
        roof(0, haunted ? Color(red: 0.24, green: 0.12, blue: 0.34) : Color(red: 0.66, green: 0.24, blue: 0.16))
        if snow { roof(w * 0.05, Color(red: 0.92, green: 0.96, blue: 1)) }
        for x in [-0.30, 0.16] {
            glow(c, CGPoint(x: at.x + (x + 0.07) * w, y: top + w * 0.17), w * 0.20, lamp, 0.35 * light)
            c.fill(Path(roundedRect: CGRect(x: at.x + x * w, y: top + w * 0.10, width: w * 0.14, height: w * 0.14), cornerRadius: 2), with: .color(lamp.opacity(light)))
        }
        c.fill(Path(roundedRect: CGRect(x: at.x - w * 0.08, y: top + w * 0.12, width: w * 0.16, height: w * 0.34), cornerRadius: 2), with: .color(.black.opacity(0.45)))
    }

    func stove(_ c: GraphicsContext, _ at: CGPoint, _ r: Double, _ t: Double) {
        glow(c, CGPoint(x: at.x, y: at.y - 4), r * 1.9, .orange, 0.42 + 0.10 * sin(t * 9))
        for (n, x) in [-0.45, -0.15, 0.15, 0.45].enumerated() {
            let tall = r * (0.62 + 0.16 * sin(t * 8 + Double(n) * 1.9)), base = CGPoint(x: at.x + x * r, y: at.y + 6), lean = 4 * sin(t * 6 + Double(n))
            for (scale, color) in [(1.0, Color(red: 1, green: 0.42, blue: 0.10)), (0.55, Color(red: 1, green: 0.86, blue: 0.32))] {
                var flame = Path(); flame.move(to: CGPoint(x: base.x - r * 0.18 * scale, y: base.y))
                flame.addQuadCurve(to: CGPoint(x: base.x + lean, y: base.y - tall * scale), control: CGPoint(x: base.x - r * 0.22 * scale, y: base.y - tall * 0.5 * scale))
                flame.addQuadCurve(to: CGPoint(x: base.x + r * 0.18 * scale, y: base.y), control: CGPoint(x: base.x + r * 0.22 * scale, y: base.y - tall * 0.5 * scale))
                c.fill(flame, with: .color(color.opacity(0.9)))
            }
        }
        let metal = Color(red: 0.30, green: 0.31, blue: 0.36), top = at.y - r * 1.45
        c.fill(Path(roundedRect: CGRect(x: at.x - r * 0.75, y: top, width: r * 1.5, height: r * 1.1), cornerRadius: r * 0.16),
               with: .linearGradient(Gradient(colors: [metal, Color(red: 0.15, green: 0.15, blue: 0.19)]), startPoint: CGPoint(x: at.x - r, y: top), endPoint: CGPoint(x: at.x + r, y: top)))
        c.stroke(Path(ellipseIn: CGRect(x: at.x - r * 0.95, y: top + r * 0.25, width: r * 0.3, height: r * 0.3)), with: .color(metal), lineWidth: 3)
        c.stroke(Path(ellipseIn: CGRect(x: at.x + r * 0.65, y: top + r * 0.25, width: r * 0.3, height: r * 0.3)), with: .color(metal), lineWidth: 3)
        cake(c, CGPoint(x: at.x - r * 0.28, y: top + 5), r * 0.5)
        cake(c, CGPoint(x: at.x + r * 0.26, y: top + 5), r * 0.5)
        c.fill(Path(roundedRect: CGRect(x: at.x - r * 0.82, y: top, width: r * 1.64, height: r * 0.15), cornerRadius: r * 0.07), with: .color(Color(red: 0.46, green: 0.47, blue: 0.53)))
        for n in 0..<4 {
            let p = (t * 0.32 + Double(n) / 4).truncatingRemainder(dividingBy: 1), size = r * (0.25 + 0.55 * p)
            glow(c, CGPoint(x: at.x + 9 * sin(t + Double(n) * 2), y: top - r * 0.4 - 90 * p), size, .white, 0.34 * sin(p * .pi))
        }
    }

    func cake(_ c: GraphicsContext, _ at: CGPoint, _ w: Double) {
        let box = CGRect(x: at.x - w / 2, y: at.y - w, width: w, height: w)
        c.fill(Path(roundedRect: box, cornerRadius: w * 0.10), with: .linearGradient(Gradient(colors: [Color(red: 0.36, green: 0.62, blue: 0.26), Color(red: 0.17, green: 0.38, blue: 0.15)]), startPoint: box.origin, endPoint: CGPoint(x: box.maxX, y: box.maxY)))
        for f in [0.33, 0.67] {
            c.fill(Path(CGRect(x: box.minX + w * f - 0.7, y: box.minY, width: 1.4, height: w)), with: .color(Color(red: 0.95, green: 0.88, blue: 0.62)))
            c.fill(Path(CGRect(x: box.minX, y: box.minY + w * f - 0.7, width: w, height: 1.4)), with: .color(Color(red: 0.95, green: 0.88, blue: 0.62)))
        }
    }

    func balloon(_ c: GraphicsContext, _ color: Color, _ t: Double) {
        let top = CGPoint(x: -8 + 4 * sin(t * 2), y: -46)
        var line = Path(); line.move(to: .zero); line.addQuadCurve(to: CGPoint(x: top.x, y: top.y + 12), control: CGPoint(x: 6, y: -20))
        c.stroke(line, with: .color(.white.opacity(0.5)), lineWidth: 1)
        c.fill(Path(ellipseIn: CGRect(x: top.x - 10, y: top.y - 12, width: 20, height: 24)), with: .color(color.opacity(0.92)))
        c.fill(Path(ellipseIn: CGRect(x: top.x - 5, y: top.y - 8, width: 5, height: 7)), with: .color(.white.opacity(0.5)))
    }

    func bloom(_ c: GraphicsContext, _ at: CGPoint, _ r: Double, _ color: Color) {
        for (dx, dy, size) in [(-0.5, 0.05, 0.75), (0.5, 0.05, 0.75), (0, 0.3, 0.85), (0, -0.25, 0.8)] {
            c.fill(Path(ellipseIn: CGRect(x: at.x + (dx - size) * r, y: at.y + (dy - size) * r, width: size * 2 * r, height: size * 2 * r)), with: .color(color))
        }
        for (n, size) in [0.78, 0.52, 0.26].enumerated() {
            var petal = Path(); petal.addArc(center: at, radius: size * r, startAngle: .degrees(Double(n) * 95), endAngle: .degrees(Double(n) * 95 + 230), clockwise: false)
            c.stroke(petal, with: .color(.black.opacity(0.24)), style: StrokeStyle(lineWidth: max(0.8, r * 0.11), lineCap: .round))
        }
    }

    func rose(_ c: GraphicsContext, _ at: CGPoint, _ height: Double, _ color: Color, _ sway: Double) {
        let top = CGPoint(x: at.x + sway, y: at.y - height), green = Color(red: 0.24, green: 0.56, blue: 0.32)
        var stem = Path(); stem.move(to: at); stem.addQuadCurve(to: top, control: CGPoint(x: at.x - 6, y: at.y - height * 0.5))
        c.stroke(stem, with: .color(green), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        for (m, f) in [(1.0, 0.35), (-1.0, 0.55)] {
            let root = CGPoint(x: at.x - 3 + sway * f, y: at.y - height * f), tip = CGPoint(x: root.x + 22 * m, y: root.y - 12)
            var leaf = Path(); leaf.move(to: root); leaf.addQuadCurve(to: tip, control: CGPoint(x: root.x + 8 * m, y: root.y - 16)); leaf.addQuadCurve(to: root, control: CGPoint(x: root.x + 16 * m, y: root.y + 3))
            c.fill(leaf, with: .color(green))
        }
        bloom(c, top, height * 0.12 + 4, color)
    }

    func bouquet(_ c: GraphicsContext, _ color: Color) {
        var wrap = Path(); wrap.move(to: CGPoint(x: 0, y: 10)); wrap.addLine(to: CGPoint(x: -13, y: -16)); wrap.addLine(to: CGPoint(x: 15, y: -16)); wrap.closeSubpath()
        c.fill(wrap, with: .color(Color(red: 1, green: 0.90, blue: 0.86)))
        for (x, y) in [(-9.0, -20.0), (10, -20), (0, -27), (1, -17)] { bloom(c, CGPoint(x: x, y: y), 6.5, color) }
    }

    func gift(_ c: GraphicsContext, _ at: CGPoint, _ w: Double, _ color: Color, _ ribbon: Color) {
        c.fill(Path(roundedRect: CGRect(x: at.x - w / 2, y: at.y - w * 0.8, width: w, height: w * 0.8), cornerRadius: 2), with: .color(color.opacity(0.9)))
        c.fill(Path(CGRect(x: at.x - w * 0.08, y: at.y - w * 0.8, width: w * 0.16, height: w * 0.8)), with: .color(ribbon))
        c.fill(Path(CGRect(x: at.x - w / 2, y: at.y - w * 0.58, width: w, height: w * 0.14)), with: .color(ribbon))
        for m in [-1.0, 1.0] { c.stroke(Path(ellipseIn: CGRect(x: at.x + (m * 0.14 - 0.13) * w, y: at.y - w * 1.0, width: w * 0.26, height: w * 0.2)), with: .color(ribbon), lineWidth: 1.8) }
    }

    func table(_ c: GraphicsContext, _ at: CGPoint) {
        let wood = Color(red: 0.48, green: 0.26, blue: 0.15), crust = Color(red: 0.88, green: 0.56, blue: 0.24)
        for x in [-62.0, 56] { c.fill(Path(CGRect(x: at.x + x, y: at.y - 32, width: 6, height: 34)), with: .color(wood)) }
        c.fill(Path(roundedRect: CGRect(x: at.x - 76, y: at.y - 38, width: 152, height: 8), cornerRadius: 3), with: .color(wood))
        for (x, y) in [(-46.0, -38.0), (-18, -38), (-32, -52)] {
            c.fill(Path(roundedRect: CGRect(x: at.x + x - 13, y: at.y + y - 14, width: 26, height: 14), cornerRadius: 4), with: .color(crust))
            c.fill(Path(ellipseIn: CGRect(x: at.x + x - 9, y: at.y + y - 16, width: 18, height: 6)), with: .color(Color(red: 1, green: 0.78, blue: 0.42)))
        }
        c.fill(Path(ellipseIn: CGRect(x: at.x + 14, y: at.y - 60, width: 30, height: 24)), with: .color(Color(red: 0.86, green: 0.92, blue: 0.94)))
        c.stroke(Path(ellipseIn: CGRect(x: at.x + 38, y: at.y - 56, width: 14, height: 13)), with: .color(Color(red: 0.86, green: 0.92, blue: 0.94)), lineWidth: 2.4)
        c.fill(Path(ellipseIn: CGRect(x: at.x + 25, y: at.y - 65, width: 8, height: 7)), with: .color(crust))
    }

    func pumpkin(_ c: GraphicsContext, _ at: CGPoint, _ r: Double, _ t: Double) {
        let lit = 0.72 + 0.28 * sin(t * 6.3) * sin(t * 2.9)
        glow(c, at, r * 1.9, .orange, 0.30 * lit)
        c.fill(Path(roundedRect: CGRect(x: at.x - r * 0.10, y: at.y - r * 1.02, width: r * 0.22, height: r * 0.36), cornerRadius: r * 0.06), with: .color(Color(red: 0.32, green: 0.50, blue: 0.20)))
        for (dx, w, shade) in [(-0.52, 0.50, 0.80), (0.52, 0.50, 0.80), (-0.27, 0.52, 0.92), (0.27, 0.52, 0.92), (0, 0.44, 1.0)] {
            c.fill(Path(ellipseIn: CGRect(x: at.x + (dx - w) * r, y: at.y - r * 0.78, width: w * 2 * r, height: r * 1.56)), with: .color(Color(red: 0.98 * shade, green: 0.48 * shade, blue: 0.10)))
        }
        var face = Path()
        for m in [-1.0, 1.0] {
            face.move(to: CGPoint(x: at.x + m * r * 0.36, y: at.y - r * 0.42)); face.addLine(to: CGPoint(x: at.x + m * r * 0.58, y: at.y - r * 0.06)); face.addLine(to: CGPoint(x: at.x + m * r * 0.16, y: at.y - r * 0.06)); face.closeSubpath()
        }
        face.move(to: CGPoint(x: at.x - r * 0.62, y: at.y + r * 0.12))
        for (x, y) in [(-0.36, 0.26), (-0.22, 0.14), (0, 0.30), (0.22, 0.14), (0.36, 0.26), (0.62, 0.12)] { face.addLine(to: CGPoint(x: at.x + x * r, y: at.y + y * r)) }
        face.addQuadCurve(to: CGPoint(x: at.x - r * 0.62, y: at.y + r * 0.12), control: CGPoint(x: at.x, y: at.y + r * 0.98))
        c.fill(face, with: .color(Color(red: 1, green: 0.90, blue: 0.40).opacity(0.55 + 0.45 * lit)))
    }

    func ghost(_ c: GraphicsContext, _ at: CGPoint, _ h: Double, _ alpha: Double) {
        let w = h * 0.36
        var sheet = Path(); sheet.move(to: CGPoint(x: at.x - w, y: at.y + h * 0.5))
        sheet.addLine(to: CGPoint(x: at.x - w * 0.9, y: at.y - h * 0.15))
        sheet.addCurve(to: CGPoint(x: at.x + w * 0.9, y: at.y - h * 0.15), control1: CGPoint(x: at.x - w * 0.8, y: at.y - h * 0.68), control2: CGPoint(x: at.x + w * 0.8, y: at.y - h * 0.68))
        sheet.addLine(to: CGPoint(x: at.x + w, y: at.y + h * 0.5))
        for n in 0..<3 {
            let x = at.x + w - Double(n) * w * 2 / 3
            sheet.addQuadCurve(to: CGPoint(x: x - w * 2 / 3, y: at.y + h * 0.5), control: CGPoint(x: x - w / 3, y: at.y + h * 0.32))
        }
        c.fill(sheet, with: .color(Color(red: 0.93, green: 0.93, blue: 1).opacity(alpha)))
        for (x, y, s) in [(-0.30, -0.18, 0.09), (0.30, -0.18, 0.09), (0, 0.0, 0.11)] {
            c.fill(Path(ellipseIn: CGRect(x: at.x + x * w - s * h * 0.45, y: at.y + y * h - s * h * 0.6, width: s * h * 0.9, height: s * h * 1.2)), with: .color(.black.opacity(0.8 * alpha)))
        }
    }

    func snowman(_ c: GraphicsContext, _ at: CGPoint, _ r: Double, _ t: Double) {
        let snow = Color(red: 0.95, green: 0.97, blue: 1), coal = Color(red: 0.12, green: 0.12, blue: 0.16), head = CGPoint(x: at.x, y: at.y - r * 2.25)
        for (m, a) in [(1.0, 0.5 + 0.2 * sin(t * 3)), (-1.0, 0.5)] {
            var arm = Path(); arm.move(to: CGPoint(x: at.x + m * r * 0.7, y: at.y - r * 1.2)); arm.addLine(to: CGPoint(x: at.x + m * r * 1.7, y: at.y - r * (1.3 + a)))
            c.stroke(arm, with: .color(.brown), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
        c.fill(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r * 1.8, width: r * 2, height: r * 1.9)), with: .color(snow))
        c.fill(Path(ellipseIn: CGRect(x: head.x - r * 0.66, y: head.y - r * 0.66, width: r * 1.32, height: r * 1.32)), with: .color(snow))
        c.fill(Path(roundedRect: CGRect(x: at.x - r * 0.62, y: at.y - r * 1.80, width: r * 1.24, height: r * 0.26), cornerRadius: r * 0.12), with: .color(.red))
        for (x, y) in [(-0.22, -2.38), (0.22, -2.38), (0, -1.25), (0, -0.85)] { c.fill(Path(ellipseIn: CGRect(x: at.x + x * r - 2.2, y: at.y + y * r - 2.2, width: 4.4, height: 4.4)), with: .color(coal)) }
        var nose = Path(); nose.move(to: CGPoint(x: head.x, y: head.y)); nose.addLine(to: CGPoint(x: head.x + r * 0.62, y: head.y + r * 0.12)); nose.addLine(to: CGPoint(x: head.x, y: head.y + r * 0.2)); nose.closeSubpath()
        c.fill(nose, with: .color(.orange))
        c.fill(Path(CGRect(x: head.x - r * 0.72, y: head.y - r * 0.62, width: r * 1.44, height: r * 0.14)), with: .color(coal))
        c.fill(Path(CGRect(x: head.x - r * 0.44, y: head.y - r * 1.22, width: r * 0.88, height: r * 0.64)), with: .color(coal))
        c.fill(Path(CGRect(x: head.x - r * 0.44, y: head.y - r * 0.78, width: r * 0.88, height: r * 0.14)), with: .color(.red))
    }

    func sleigh(_ still: GraphicsContext, _ at: CGPoint, _ t: Double) {
        var c = still
        c.translateBy(x: at.x, y: at.y)
        c.rotate(by: .degrees(3 * sin(t * 1.1)))
        let gold = Color(red: 1, green: 0.80, blue: 0.34), fur = Color(red: 0.62, green: 0.40, blue: 0.24)
        for n in 0..<2 {
            let x = -78.0 - Double(n) * 52, gait = 7 * sin(t * 7 + Double(n))
            var rein = Path(); rein.move(to: CGPoint(x: -20, y: -8)); rein.addLine(to: CGPoint(x: x, y: -8))
            c.stroke(rein, with: .color(gold.opacity(0.6)), lineWidth: 1.2)
            var legs = Path()
            for (from, m) in [(-12.0, 1.0), (-8, -1), (10, 1), (13, -1)] { legs.move(to: CGPoint(x: x + from, y: -2)); legs.addLine(to: CGPoint(x: x + from + gait * m, y: 16)) }
            legs.move(to: CGPoint(x: x - 13, y: -8)); legs.addLine(to: CGPoint(x: x - 22, y: -22))
            c.stroke(legs, with: .color(fur), style: StrokeStyle(lineWidth: 3.4, lineCap: .round))
            c.fill(Path(ellipseIn: CGRect(x: x - 18, y: -14, width: 36, height: 16)), with: .color(fur))
            c.fill(Path(ellipseIn: CGRect(x: x - 33, y: -29, width: 17, height: 10)), with: .color(fur))
            var horn = Path(); horn.move(to: CGPoint(x: x - 21, y: -28)); horn.addLine(to: CGPoint(x: x - 17, y: -42)); horn.move(to: CGPoint(x: x - 19, y: -35)); horn.addLine(to: CGPoint(x: x - 11, y: -39))
            c.stroke(horn, with: .color(Color(red: 0.86, green: 0.72, blue: 0.52)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            if n == 1 { glow(c, CGPoint(x: x - 33, y: -25), 13, .red, 0.8); c.fill(Path(ellipseIn: CGRect(x: x - 36, y: -28, width: 6, height: 6)), with: .color(.red)) }
        }
        c.fill(Path(ellipseIn: CGRect(x: 18, y: -46, width: 34, height: 38)), with: .color(Color(red: 0.48, green: 0.30, blue: 0.18)))
        c.fill(Path(roundedRect: CGRect(x: -8, y: -34, width: 24, height: 28), cornerRadius: 9), with: .color(.red))
        c.fill(Path(ellipseIn: CGRect(x: -7, y: -50, width: 19, height: 19)), with: .color(Color(red: 0.98, green: 0.78, blue: 0.62)))
        c.fill(Path(ellipseIn: CGRect(x: -10, y: -43, width: 19, height: 16)), with: .color(.white))
        var cap = Path(); cap.move(to: CGPoint(x: -8, y: -45)); cap.addLine(to: CGPoint(x: 13, y: -45)); cap.addLine(to: CGPoint(x: 19, y: -61)); cap.closeSubpath()
        c.fill(cap, with: .color(.red))
        c.fill(Path(ellipseIn: CGRect(x: 15, y: -65, width: 8, height: 8)), with: .color(.white))
        var hull = Path(); hull.move(to: CGPoint(x: -26, y: -16)); hull.addQuadCurve(to: CGPoint(x: 52, y: -24), control: CGPoint(x: 12, y: -4))
        hull.addQuadCurve(to: CGPoint(x: 38, y: 12), control: CGPoint(x: 56, y: 8)); hull.addLine(to: CGPoint(x: -12, y: 12)); hull.addQuadCurve(to: CGPoint(x: -26, y: -16), control: CGPoint(x: -30, y: 4))
        c.fill(hull, with: .color(Color(red: 0.80, green: 0.10, blue: 0.14)))
        var runner = Path(); runner.move(to: CGPoint(x: 50, y: 20)); runner.addLine(to: CGPoint(x: -26, y: 20)); runner.addQuadCurve(to: CGPoint(x: -36, y: 8), control: CGPoint(x: -38, y: 20))
        c.stroke(runner, with: .color(gold), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        for n in 0..<7 {
            let p = (t * 0.7 + Double(n) / 7).truncatingRemainder(dividingBy: 1)
            c.fill(star(CGPoint(x: 58 + 90 * p, y: 6 + 9 * sin(Double(n) * 2.3 + t)), 4 * (1 - p) + 1), with: .color(gold.opacity(1 - p)))
        }
    }

    func skyline(_ c: GraphicsContext, _ wide: Double, _ t: Double) {
        var x = 10.0, n = 0
        while x > -wide {
            let w = 34 + Double(n * 37 % 26), h = 46 + Double(n * 53 % 78)
            c.fill(Path(CGRect(x: x - w, y: -h, width: w - 3, height: h + 10)), with: .color(Color(red: 0.085, green: 0.10, blue: 0.21)))
            for row in 0..<Int(h / 18) {
                for column in 0..<Int(w / 13) where (n * 7 + row * 5 + column * 3) % 4 != 0 {
                    let lit = 0.35 + 0.3 * sin(t * 0.8 + Double(n * 3 + row * 5 + column))
                    c.fill(Path(CGRect(x: x - w + 6 + Double(column) * 12, y: -h + 8 + Double(row) * 17, width: 5, height: 7)), with: .color(Color(red: 1, green: 0.84, blue: 0.48).opacity(lit)))
                }
            }
            x -= w; n += 1
        }
    }

    func beat(_ t: Double) -> Double {
        let p = t.truncatingRemainder(dividingBy: 1.5)
        return 1 + 0.07 * exp(-pow((p - 0.15) / 0.09, 2)) + 0.05 * exp(-pow((p - 0.45) / 0.10, 2))
    }

    func symbol(_ c: GraphicsContext, _ name: String, _ at: CGPoint, _ size: Double, _ color: Color, _ alpha: Double, _ turn: Double, _ scale: Double = 1) {
        var c = c
        c.translateBy(x: at.x, y: at.y)
        c.rotate(by: .degrees(turn))
        c.scaleBy(x: scale, y: scale)
        c.opacity = alpha
        c.draw(c.resolve(Text(Image(systemName: name)).font(.system(size: size)).foregroundStyle(color)), at: .zero)
    }

    func burst(_ c: GraphicsContext, _ at: CGPoint, _ radius: Double, _ rays: Int, _ color: Color, _ turn: Double) {
        let p = turn - turn.rounded(.down)
        guard p < 0.85 else { return }
        let age = p / 0.85, reach = 1 - pow(1 - age, 3), light = min(1, age * 8) * pow(1 - age, 0.8)
        for n in 0..<rays {
            let a = Double(n) / Double(rays) * 2 * .pi, far = radius * reach * (n % 2 == 0 ? 1 : 0.72), sink = age * age * radius * 0.22
            let tail = far * min(0.9, 0.25 + age * 0.6)
            let from = CGPoint(x: at.x + cos(a) * tail, y: at.y + sin(a) * tail + sink * 0.6)
            let to = CGPoint(x: at.x + cos(a) * far, y: at.y + sin(a) * far + sink)
            var ray = Path(); ray.move(to: from); ray.addLine(to: to)
            c.stroke(ray, with: .linearGradient(Gradient(colors: [color.opacity(0), color.opacity(0.75 * light)]), startPoint: from, endPoint: to),
                     style: StrokeStyle(lineWidth: 2, lineCap: .round))
            c.fill(Path(ellipseIn: CGRect(x: to.x - 2.6, y: to.y - 2.6, width: 5.2, height: 5.2)), with: .color(color.opacity(light)))
        }
    }

    func blossom(_ still: GraphicsContext, _ t: Double) {
        var c = still
        c.rotate(by: .degrees(1.1 * sin(t * 0.9)))
        let bark = Color(red: 0.36, green: 0.17, blue: 0.13)
        func branch(_ points: [(Double, Double)], _ width: Double) {
            var p = Path(); p.move(to: CGPoint(x: points[0].0, y: points[0].1))
            p.addCurve(to: CGPoint(x: points[3].0, y: points[3].1), control1: CGPoint(x: points[1].0, y: points[1].1), control2: CGPoint(x: points[2].0, y: points[2].1))
            c.stroke(p, with: .color(bark), style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
        branch([(10, -40), (-90, -100), (-190, -80), (-330, -190)], 9)
        branch([(-120, -88), (-150, -150), (-130, -200), (-175, -270)], 6)
        branch([(-230, -108), (-300, -90), (-350, -110), (-430, -80)], 5)
        branch([(-40, -70), (-50, -140), (-30, -190), (-55, -240)], 5)
        let pink = Color(red: 1, green: 0.56, blue: 0.66), gold = Color(red: 1, green: 0.80, blue: 0.30)
        for (n, f) in [(-330.0, -190.0, 21.0), (-268, -140, 17), (-175, -270, 20), (-143, -205, 16), (-430, -80, 17), (-352, -103, 14),
                       (-55, -240, 18), (-40, -165, 15), (-205, -92, 18), (-110, -92, 15), (-300, -168, 12), (-160, -236, 11)].enumerated() {
            flower(c, CGPoint(x: f.0, y: f.1), f.2, n % 4 == 3 ? gold : pink, Double(n) * 23 + 7 * sin(t * 1.5 + Double(n)))
        }
    }

    func flower(_ c: GraphicsContext, _ at: CGPoint, _ r: Double, _ color: Color, _ turn: Double) {
        var c = c
        c.translateBy(x: at.x, y: at.y)
        c.rotate(by: .degrees(turn))
        var petals = Path()
        for n in 0..<5 { petals.addEllipse(in: CGRect(x: -r * 0.46, y: -r * 1.05, width: r * 0.92, height: r), transform: CGAffineTransform(rotationAngle: Double(n) * 0.4 * .pi)) }
        c.fill(petals, with: .color(color.opacity(0.88)))
        c.fill(Path(ellipseIn: CGRect(x: -r * 0.24, y: -r * 0.24, width: r * 0.48, height: r * 0.48)), with: .color(Color(red: 1, green: 0.93, blue: 0.62)))
    }

    func moon(_ c: GraphicsContext, _ at: CGPoint, _ r: Double, _ color: Color, _ halo: Double) {
        let glow = r * 2.1 * halo
        c.fill(Path(ellipseIn: CGRect(x: at.x - glow, y: at.y - glow, width: glow * 2, height: glow * 2)),
               with: .radialGradient(Gradient(colors: [color.opacity(0.26 * halo), .clear]), center: at, startRadius: r * 0.8, endRadius: glow))
        c.fill(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)),
               with: .linearGradient(Gradient(colors: [color.opacity(0.85), color.opacity(0.5)]),
                                     startPoint: CGPoint(x: at.x, y: at.y - r), endPoint: CGPoint(x: at.x, y: at.y + r)))
    }

    func lantern(_ still: GraphicsContext, _ hook: CGPoint, _ r: Double, _ t: Double) {
        var c = still
        c.translateBy(x: hook.x, y: hook.y - r * 2.4 + 5 * sin(t * 0.8))
        c.rotate(by: .degrees(8 * sin(t * 1.25)))
        let at = CGPoint(x: 0, y: r * 2.4)
        let gold = Color(red: 1, green: 0.78, blue: 0.34)
        c.fill(Path(ellipseIn: CGRect(x: at.x - r * 2, y: at.y - r * 2, width: r * 4, height: r * 4)),
               with: .radialGradient(Gradient(colors: [Color.red.opacity(0.35), .clear]), center: at, startRadius: 0, endRadius: r * 2))
        c.fill(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r * 0.8, width: r * 2, height: r * 1.6)), with: .color(Color(red: 0.93, green: 0.26, blue: 0.20).opacity(0.9)))
        c.stroke(Path(ellipseIn: CGRect(x: at.x - r * 0.45, y: at.y - r * 0.8, width: r * 0.9, height: r * 1.6)), with: .color(gold.opacity(0.6)), lineWidth: 1.2)
        for y in [-0.95, 0.75] { c.fill(Path(CGRect(x: at.x - r * 0.4, y: at.y + y * r, width: r * 0.8, height: r * 0.2)), with: .color(gold)) }
        for x in [-0.2, 0, 0.2] {
            c.fill(Path(CGRect(x: at.x + x * r - 0.7, y: at.y + r * 0.95, width: 1.4, height: r * 0.8)), with: .color(gold.opacity(0.7)))
        }
    }

    func bat(_ c: GraphicsContext, _ at: CGPoint, _ s: Double, _ wing: Double) {
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: at.x + x * s * wing, y: at.y + y * s) }
        var b = Path(); b.move(to: p(0, -0.14))
        for m in [1.0, -1.0] {
            b.move(to: p(0, -0.12))
            b.addLine(to: p(0.09 * m, -0.28)); b.addLine(to: p(0.16 * m, -0.08))
            b.addQuadCurve(to: p(1 * m, -0.3), control: p(0.5 * m, -0.5))
            b.addQuadCurve(to: p(0.66 * m, 0.12), control: p(0.78 * m, -0.12))
            b.addQuadCurve(to: p(0.32 * m, 0.14), control: p(0.48 * m, -0.04))
            b.addQuadCurve(to: p(0, 0.36), control: p(0.14 * m, 0.08))
            b.closeSubpath()
        }
        c.fill(b, with: .color(Color(red: 0.06, green: 0.03, blue: 0.09)))
    }

    func pine(_ c: GraphicsContext, _ x: Double, _ height: Double, _ t: Double) {
        let foot = -30 + abs(x) * 0.05
        for n in 0..<3 {
            let top = foot - height + Double(n) * height * 0.24, wide = height * (0.17 + 0.085 * Double(n)), low = top + height * 0.42
            var t = Path(); t.move(to: CGPoint(x: x, y: top)); t.addLine(to: CGPoint(x: x + wide, y: low)); t.addLine(to: CGPoint(x: x - wide, y: low)); t.closeSubpath()
            c.fill(t, with: .linearGradient(Gradient(colors: [Color(red: 0.16, green: 0.46, blue: 0.33), Color(red: 0.05, green: 0.22, blue: 0.16)]),
                                            startPoint: CGPoint(x: x, y: top), endPoint: CGPoint(x: x, y: low)))
        }
        for (n, bulb) in [(-0.10, 0.42, Color.red), (0.12, 0.58, .yellow), (-0.17, 0.74, .yellow), (0.02, 0.80, .red), (0.2, 0.84, .cyan)].enumerated() {
            let (dx, dy, tint) = bulb, r = height * 0.02 + 1, lit = 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 2.6 + Double(n) * 2.1 + x))
            c.fill(Path(ellipseIn: CGRect(x: x + dx * height - r * 3, y: foot - height + dy * height - r * 3, width: r * 6, height: r * 6)),
                   with: .radialGradient(Gradient(colors: [tint.opacity(0.4 * lit), .clear]), center: CGPoint(x: x + dx * height, y: foot - height + dy * height), startRadius: 0, endRadius: r * 3))
            c.fill(Path(ellipseIn: CGRect(x: x + dx * height - r, y: foot - height + dy * height - r, width: r * 2, height: r * 2)), with: .color(tint.opacity(lit)))
        }
        symbol(c, "star.fill", CGPoint(x: x, y: foot - height - height * 0.03), height * 0.12, .yellow, 0.95, 0)
    }
    // End: Objects
}
// End: HolidayScene

// MARK: - HolidayDrift
// Falling particles. Links: Holiday.swift.
struct HolidayDrift: NSViewRepresentable {
    let holiday: Holiday

    func makeNSView(context: Context) -> Field { Field() }
    func updateNSView(_ view: Field, context: Context) { view.show(holiday) }

    final class Field: NSView {
        private let emitter = CAEmitterLayer()
        private var holiday: Holiday?
        private var watches: [NSObjectProtocol] = []

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            layer?.masksToBounds = true
            layer?.addSublayer(emitter)
            emitter.emitterShape = .line
        }

        required init?(coder: NSCoder) { nil }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            watches.forEach(NotificationCenter.default.removeObserver)
            watches = [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification, NSWindow.didChangeOcclusionStateNotification].map {
                NotificationCenter.default.addObserver(forName: $0, object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.rest() }
                }
            }
            rest()
        }

        isolated deinit { watches.forEach(NotificationCenter.default.removeObserver) }

        override func layout() {
            super.layout()
            place()
        }

        func show(_ next: Holiday) {
            guard next != holiday else { return }
            holiday = next
            let drift = next.drift, up = drift.rises ? 1.0 : -1.0
            let cell = CAEmitterCell()
            cell.contents = Self.picture(drift.glyph, drift.color)
            cell.birthRate = 3
            cell.lifetime = 26
            cell.velocity = 34
            cell.velocityRange = 14
            cell.emissionLongitude = up * .pi / 2
            cell.emissionRange = .pi / 8
            cell.scale = 0.16
            cell.scaleRange = 0.09
            cell.alphaRange = 0.35
            cell.alphaSpeed = -0.03
            cell.color = NSColor.white.withAlphaComponent(0.75).cgColor
            cell.spinRange = drift.glyph == "circle.fill" ? 0 : 0.7
            var cells = [cell]
            if next == .tet, let gold = cell.copy() as? CAEmitterCell {
                gold.contents = Self.picture(drift.glyph, NSColor(red: 1, green: 0.82, blue: 0.24, alpha: 1))
                cells.append(gold)
            }
            emitter.emitterCells = cells
            place()
        }

        private func place() {
            guard let holiday else { return }
            emitter.frame = bounds
            emitter.emitterPosition = CGPoint(x: bounds.midX, y: holiday.drift.rises ? -12 : bounds.maxY + 12)
            emitter.emitterSize = CGSize(width: bounds.width, height: 1)
        }

        private func rest() {
            let moving = window?.isKeyWindow == true && window?.occlusionState.contains(.visible) == true
            emitter.birthRate = moving ? 1 : 0
        }

        private static func picture(_ glyph: String, _ color: NSColor) -> CGImage? {
            let image = NSImage(size: NSSize(width: 64, height: 64), flipped: false) { box in
                if glyph == "petal" {
                    color.setFill()
                    let p = NSBezierPath()
                    p.move(to: NSPoint(x: 32, y: 6))
                    p.curve(to: NSPoint(x: 32, y: 58), controlPoint1: NSPoint(x: 62, y: 22), controlPoint2: NSPoint(x: 52, y: 54))
                    p.curve(to: NSPoint(x: 32, y: 6), controlPoint1: NSPoint(x: 12, y: 54), controlPoint2: NSPoint(x: 2, y: 22))
                    p.fill()
                    return true
                }
                NSImage(systemSymbolName: glyph, accessibilityDescription: nil)?
                    .withSymbolConfiguration(.init(pointSize: 44, weight: .regular).applying(.init(paletteColors: [color])))?
                    .draw(in: box.insetBy(dx: 6, dy: 6))
                return true
            }
            return image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        }
    }
}
// End: HolidayDrift
#endif
