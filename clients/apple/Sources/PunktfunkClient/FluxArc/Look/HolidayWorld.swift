#if os(macOS)
import PunktfunkShared
import SwiftUI

// MARK: - Nation
// Flag of national holidays.
enum Nation { case vietnam, japan, ireland, thailand, india, mexico, usa }
// End: Nation

// MARK: - HolidayScene
// Drawing of the holiday scenes, second set. Links: HolidayLook.swift.
extension HolidayScene {
    private func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }

    // MARK: - Shapes
    // Drawing helpers and flags.
    private func dot(_ c: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ color: Color) {
        c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(color))
    }

    private func oval(_ c: GraphicsContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color) {
        c.fill(Path(ellipseIn: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h)), with: .color(color))
    }

    private func box(_ c: GraphicsContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color, round: Double = 0) {
        c.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: round), with: .color(color))
    }

    private func shape(_ c: GraphicsContext, _ points: [(Double, Double)], _ color: Color) {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
        c.fill(path, with: .color(color))
    }

    private func line(_ c: GraphicsContext, _ points: [(Double, Double)], _ color: Color, _ width: Double) {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
        c.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private func words(_ c: GraphicsContext, _ text: String, _ x: Double, _ y: Double, _ size: Double, _ color: Color, _ weight: Font.Weight = .bold, design: Font.Design = .rounded) {
        c.draw(c.resolve(Text(verbatim: text).font(.system(size: size, weight: weight, design: design)).foregroundStyle(color)), at: CGPoint(x: x, y: y))
    }

    func flag(_ c: GraphicsContext, _ at: CGPoint, _ pole: Double, _ width: Double, _ t: Double, _ nation: Nation = .vietnam) {
        box(c, at.x - 1, at.y - pole, 2, pole, rgb(0.86, 0.80, 0.66))
        let height = width * 0.66, top = at.y - pole
        func spot(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: at.x + x * width, y: top + y * height + sin(t * 3.2 - x * 5) * width * 0.07 * x) }
        func band(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color) {
            let steps = max(1, Int(w * 8))
            var cloth = Path()
            cloth.addLines((0...steps).map { spot(x + w * Double($0) / Double(steps), y) } + (0...steps).reversed().map { spot(x + w * Double($0) / Double(steps), y + h) })
            cloth.closeSubpath()
            c.fill(cloth, with: .color(color))
        }
        let middle = spot(0.5, 0.5)
        switch nation {
        case .vietnam:
            band(0, 0, 1, 1, rgb(0.90, 0.12, 0.12))
            c.fill(star(CGPoint(x: middle.x, y: middle.y + height * 0.02), height * 0.30), with: .color(rgb(1, 0.85, 0.10)))
        case .japan:
            band(0, 0, 1, 1, .white)
            dot(c, middle.x, middle.y, height * 0.30, rgb(0.80, 0.05, 0.18))
        case .ireland:
            for (n, color) in [rgb(0.09, 0.61, 0.38), .white, rgb(1, 0.53, 0.24)].enumerated() { band(Double(n) / 3, 0, 1.0 / 3, 1, color) }
        case .thailand:
            band(0, 0, 1, 1, rgb(0.72, 0.10, 0.18))
            band(0, 1.0 / 6, 1, 4.0 / 6, .white)
            band(0, 2.0 / 6, 1, 2.0 / 6, rgb(0.18, 0.16, 0.40))
        case .india:
            for (n, color) in [rgb(1, 0.60, 0.20), .white, rgb(0.07, 0.53, 0.03)].enumerated() { band(0, Double(n) / 3, 1, 1.0 / 3, color) }
            let r = height * 0.14, navy = rgb(0, 0, 0.50)
            var wheel = Path(ellipseIn: CGRect(x: middle.x - r, y: middle.y - r, width: r * 2, height: r * 2))
            for n in 0..<12 { wheel.move(to: middle); wheel.addLine(to: CGPoint(x: middle.x + cos(Double(n) * .pi / 6) * r, y: middle.y + sin(Double(n) * .pi / 6) * r)) }
            c.stroke(wheel, with: .color(navy), lineWidth: max(0.5, height * 0.018))
        case .mexico:
            for (n, color) in [rgb(0, 0.41, 0.28), .white, rgb(0.81, 0.07, 0.15)].enumerated() { band(Double(n) / 3, 0, 1.0 / 3, 1, color) }
            let r = height * 0.13
            var wreath = Path(); wreath.addArc(center: middle, radius: r, startAngle: .degrees(10), endAngle: .degrees(170), clockwise: false)
            c.stroke(wreath, with: .color(rgb(0.20, 0.50, 0.24)), lineWidth: r * 0.32)
            oval(c, middle.x, middle.y - r * 0.15, r * 1.1, r * 1.3, rgb(0.48, 0.30, 0.14))
            oval(c, middle.x + r * 0.45, middle.y - r * 0.75, r * 0.7, r * 0.6, rgb(0.48, 0.30, 0.14))
        case .usa:
            band(0, 0, 1, 1, .white)
            for n in stride(from: 0, to: 13, by: 2) { band(0, Double(n) / 13, 1, 1.0 / 13, rgb(0.70, 0.13, 0.20)) }
            band(0, 0, 0.4, 7.0 / 13, rgb(0.24, 0.23, 0.43))
            for row in 0..<9 {
                for column in 0..<(row % 2 == 0 ? 6 : 5) {
                    let p = spot(0.4 * (Double(column) + (row % 2 == 0 ? 0.5 : 1)) / 6, 7.0 / 13 * (Double(row) + 0.7) / 9.4)
                    dot(c, p.x, p.y, max(0.45, height * 0.014), .white)
                }
            }
        }
    }
    // End: Shapes

    // MARK: - Lunar new year
    // Calendar, blossoms, lion dance and Tet. Links: HolidayLook.swift.
    func almanac(_ c: GraphicsContext, _ at: CGPoint, _ t: Double, eve: Bool) {
        let clock = HolidayClock.shared, last = max(clock.lastDay, 29), days = eve ? Array(26...last) : Array(1...6)
        let live = clock.lunar.month == (eve ? 12 : 1) ? days.firstIndex(of: clock.lunar.day) : nil
        let beat = live == nil ? 2.6 : 7.0, turn = (t / beat).truncatingRemainder(dividingBy: 1)
        let index = live ?? Int(t / beat) % days.count, day = days[index]
        let paper = rgb(0.99, 0.96, 0.89), ink = eve ? rgb(0.10, 0.45, 0.26) : rgb(0.84, 0.08, 0.10), gold = rgb(1, 0.80, 0.32)

        func page(_ c: GraphicsContext, _ day: Int, _ eve: Bool) {
            let ink = eve ? rgb(0.10, 0.45, 0.26) : rgb(0.84, 0.08, 0.10)
            box(c, -44, 0, 88, 104, paper, round: 4)
            box(c, -44, 0, 88, 21, ink, round: 4)
            words(c, eve ? "THÁNG CHẠP" : "THÁNG GIÊNG", 0, 10.5, 10.5, .white, .heavy)
            if !eve { words(c, "MÙNG", 0, 32, 12, ink, .heavy) }
            words(c, "\(day)", 0, eve ? 54 : 61, 48, ink, .black)
            words(c, eve ? (day == last ? "Giao thừa" : "Còn \(last - day + 1) ngày tới Tết") : "Chúc mừng năm mới", 0, 93, eve && day == last ? 11 : 8.4, rgb(0.35, 0.22, 0.18), .semibold)
        }

        var board = c
        board.translateBy(x: at.x, y: at.y)
        board.rotate(by: .degrees(1.2 * sin(t * 0.9)))
        glow(board, CGPoint(x: 0, y: 55), 100, gold, 0.24)
        line(board, [(-26, -12), (0, -28), (26, -12)], gold, 1.6)
        box(board, -52, -14, 104, 126, rgb(0.62, 0.06, 0.08), round: 7)
        board.stroke(Path(roundedRect: CGRect(x: -52, y: -14, width: 104, height: 126), cornerRadius: 7), with: .color(gold), lineWidth: 1.6)
        for n in 0..<3 { box(board, -44 + Double(n), 2 + Double(3 - n) * 1.2, 88, 103, paper.opacity(0.55), round: 4) }
        page(board, day, eve)
        if turn < 0.32, eve ? index > 0 : true {
            let q = turn / 0.32
            var falling = board
            falling.opacity = 1 - q * q
            falling.translateBy(x: 34 * q, y: 130 * q * q)
            falling.rotate(by: .degrees(-34 * q))
            falling.scaleBy(x: 1, y: 1 - 0.35 * sin(q * .pi))
            page(falling, index > 0 ? days[index - 1] : last, eve || index == 0)
        }
        box(board, -48, -8, 96, 9, ink, round: 3)
        for x in [-30.0, 0, 30] { dot(board, x, -3.5, 2, gold) }
    }

    private func blossomTree(_ c: GraphicsContext, _ foot: CGPoint, _ height: Double, _ petals: Color, _ t: Double, lean: Double) {
        let bark = rgb(0.38, 0.20, 0.13)
        var flowers: [(CGPoint, Double)] = []
        func grow(_ from: CGPoint, _ angle: Double, _ length: Double, _ depth: Int, _ seed: Double) {
            let bend = angle + 0.018 * Double(depth) * sin(t * 1.1 + seed)
            let to = CGPoint(x: from.x + sin(bend) * length, y: from.y - cos(bend) * length)
            line(c, [(from.x, from.y), (to.x, to.y)], bark, max(2, 11 - Double(depth) * 2.4))
            if depth >= 2 { flowers.append((to, height * 0.036 + 3 * sin(seed * 7))) }
            if depth >= 3 { flowers.append((CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2), height * 0.032)) }
            guard depth < 4 else { return }
            let spread = 0.44 + 0.10 * sin(seed * 3)
            grow(to, angle - spread, length * 0.76, depth + 1, seed * 2 + 1)
            grow(to, angle + spread * 0.9, length * 0.72, depth + 1, seed * 2 + 2)
        }
        grow(foot, lean, height * 0.30, 0, 1)
        for (n, f) in flowers.enumerated() { flower(c, f.0, f.1, n % 5 == 4 ? petals.opacity(0.75) : petals, Double(n) * 31 + 8 * sin(t * 1.4 + Double(n))) }
    }

    private func garland(_ c: GraphicsContext, _ from: Double, _ to: Double, _ y: Double, _ t: Double) {
        let spans = 3, step = (to - from) / Double(spans)
        for span in 0..<spans {
            let x0 = from + Double(span) * step
            func at(_ f: Double) -> CGPoint { CGPoint(x: x0 + f * step, y: y + 46 * 4 * f * (1 - f) + 3 * sin(t * 1.2 + f * 5 + Double(span))) }
            line(c, (0...12).map { n in let p = at(Double(n) / 12); return (p.x, p.y) }, rgb(0.42, 0.28, 0.14), 2.4)
            for n in 1..<9 {
                let p = at(Double(n) / 9)
                flower(c, p, 9.5, n % 2 == 0 ? rgb(1, 0.82, 0.22) : rgb(1, 0.52, 0.64), Double(n * 40) + 10 * sin(t * 1.6 + Double(n)))
            }
            let hook = at(0.5)
            lantern(c, CGPoint(x: hook.x, y: hook.y + 34), 13, t + Double(span) * 1.3)
        }
    }

    private func envelope(_ c: GraphicsContext, _ at: CGPoint, _ w: Double) {
        box(c, at.x - w / 2, at.y - w * 0.7, w, w * 1.4, rgb(0.92, 0.08, 0.12), round: 2)
        shape(c, [(at.x - w / 2, at.y - w * 0.7), (at.x + w / 2, at.y - w * 0.7), (at.x, at.y - w * 0.3)], rgb(0.72, 0.04, 0.08))
        dot(c, at.x, at.y + w * 0.16, w * 0.22, rgb(1, 0.82, 0.30))
    }

    private func lion(_ still: GraphicsContext, _ at: CGPoint, _ t: Double) {
        var c = still
        c.translateBy(x: at.x, y: at.y)
        let hop = 7 * abs(sin(t * 4)), red = rgb(0.92, 0.12, 0.12), gold = rgb(1, 0.80, 0.24)
        for (n, x) in [6.0, 24, -92, -76].enumerated() {
            let kick = 8 * sin(t * 8 + Double(n) * .pi)
            line(c, [(x, -30 - hop), (x + kick * 0.4, -14), (x + kick, 0)], gold, 10)
            line(c, [(x + kick * 0.6, -9), (x + kick, -2)], red, 11)
            oval(c, x + kick + 4, 0, 16, 7, .white)
        }
        let top = (0...10).map { n -> (Double, Double) in let f = Double(n) / 10; return (14 - f * 122, -66 - hop - 9 * sin(f * 8 - t * 8) * (0.4 + f) - 12 * sin(f * .pi)) }
        let low = (0...10).reversed().map { n -> (Double, Double) in let f = Double(n) / 10; return (14 - f * 122, -28 - hop * 0.6 - 5 * sin(f * 8 - t * 8)) }
        shape(c, top + low, red)
        for n in stride(from: 1, to: 10, by: 2) { line(c, [top[n], low[10 - n]], gold, 6) }
        for (n, p) in low.enumerated() { dot(c, p.0, p.1, 5.5, n % 2 == 0 ? .white : gold) }
        for m in 0..<5 { line(c, [top[10], (top[10].0 - 20 - 3 * Double(m), top[10].1 - 20 + 9 * Double(m) + 6 * sin(t * 9 + Double(m)))], m % 2 == 0 ? gold : .white, 4) }

        c.translateBy(x: 32, y: -70 - hop * 1.4)
        c.rotate(by: .degrees(9 * sin(t * 4)))
        let gape = 6 + 6 * abs(sin(t * 6))
        for n in 0..<14 { let a = Double(n) / 14 * 2 * .pi; dot(c, cos(a) * 33, sin(a) * 30 - 2, 9, n % 2 == 0 ? .white : gold) }
        oval(c, 8, 18 + gape, 42, 18, rgb(0.72, 0.05, 0.08))
        oval(c, 8, 14 + gape * 0.5, 34, 14 + gape, rgb(0.20, 0.02, 0.05))
        oval(c, 0, -4, 60, 52, red)
        oval(c, 10, 13, 46, 13, .white)
        for (x, r) in [(-6.0, 11.0), (19, 10)] {
            dot(c, x, -10, r + 3, gold)
            let open = sin(t * 1.7) > 0.96 ? 0.15 : 1
            oval(c, x, -10, r * 2, r * 2 * open, .white)
            oval(c, x + 3, -9, r * 0.9, r * 1.0 * open, .black)
            line(c, [(x - 10, -25), (x, -30), (x + 10, -25)], .white, 5)
        }
        dot(c, 26, 5, 6, gold)
        line(c, [(3, -30), (7, -46)], gold, 7)
        dot(c, 8, -50, 7, rgb(0.30, 0.86, 0.52))
        for x in [-24.0, -30] { oval(c, x, -22, 14, 20, gold) }
        for n in 0..<5 { line(c, [(-4 + Double(n) * 6, 26 + gape), (-6 + Double(n) * 6 + 3 * sin(t * 6), 40 + gape)], .white, 3) }
    }

    private func kumquat(_ c: GraphicsContext, _ at: CGPoint, _ h: Double, _ t: Double) {
        shape(c, [(at.x - h * 0.20, at.y - h * 0.22), (at.x + h * 0.20, at.y - h * 0.22), (at.x + h * 0.14, at.y), (at.x - h * 0.14, at.y)], rgb(0.80, 0.12, 0.12))
        box(c, at.x - h * 0.22, at.y - h * 0.25, h * 0.44, h * 0.06, rgb(1, 0.80, 0.30), round: 2)
        for (y, w) in [(0.42, 0.62), (0.60, 0.50), (0.77, 0.34), (0.90, 0.18)] { oval(c, at.x, at.y - h * y, h * w, h * 0.32, rgb(0.13, 0.42 + 0.06 * w, 0.18)) }
        for n in 0..<17 {
            let y = 0.34 + Double(n * 7 % 17) / 17 * 0.56, x = sin(Double(n) * 2.4) * (0.30 - 0.24 * (y - 0.34) / 0.56)
            dot(c, at.x + x * h, at.y - y * h, h * 0.035 + 0.4 * sin(t * 2 + Double(n)), rgb(1, 0.62, 0.12))
        }
    }

    private func drum(_ c: GraphicsContext, _ at: CGPoint, _ r: Double) {
        box(c, at.x - r, at.y - r * 1.2, r * 2, r * 1.2, rgb(0.82, 0.10, 0.10), round: r * 0.3)
        oval(c, at.x, at.y - r * 1.2, r * 2, r * 0.6, rgb(0.98, 0.90, 0.72))
        for n in 0..<5 { dot(c, at.x - r * 0.8 + Double(n) * r * 0.4, at.y - r * 0.78, 1.8, rgb(1, 0.80, 0.30)) }
    }

    func tet(_ c: GraphicsContext, _ wide: Double, _ t: Double) {
        for (n, b) in [(-640.0, -300.0, 82.0), (-520, -255, 54), (-300, -330, 70), (-760, -230, 60), (-190, -290, 48)].enumerated() {
            burst(c, CGPoint(x: b.0, y: b.1), b.2, 18, [.yellow, .pink, .cyan, .orange, .mint][n], t / 3.1 + Double(n) * 0.21)
        }
        ground(c, rgb(0.34, 0.09, 0.07), 46)
        garland(c, -max(wide, 760), 0, -345, t)
        blossomTree(c, CGPoint(x: -95, y: -30), 300, rgb(1, 0.50, 0.63), t, lean: -0.06)
        blossomTree(c, CGPoint(x: -max(min(wide, 1040) - 130, 700), y: -30), 280, rgb(1, 0.80, 0.18), t + 2, lean: 0.06)
        flag(c, CGPoint(x: -830, y: -30), 180, 74, t)
        almanac(c, CGPoint(x: -270, y: -262), t, eve: false)
        words(c, "Chúc Mừng Năm Mới", -515, -190 + 3 * sin(t * 1.4), 34, rgb(1, 0.84, 0.38), .heavy, design: .serif)
        kumquat(c, CGPoint(x: -185, y: -18), 105, t)
        person(c, CGPoint(x: -782, y: -14), 74, rgb(0.95, 0.72, 0.16), t, arm: 0.9 + 0.5 * sin(t * 10)) { hand in line(hand, [(0, 0), (12, 5)], .brown, 3) }
        drum(c, CGPoint(x: -746, y: -10), 21)
        lion(c, CGPoint(x: -540 + 30 * sin(t * 0.55), y: -12), t)
        for (n, x) in [-424.0, -394, -364].enumerated() {
            person(c, CGPoint(x: x, y: -8 - 7 * abs(sin(t * 4 + Double(n)))), 52, [.yellow, .mint, .pink][n], t, dress: n == 2, child: true, left: true, arm: 2.5 + 0.3 * sin(t * 5 + Double(n)))
        }
        let give = 0.5 + 0.5 * sin(t * 1.1)
        person(c, CGPoint(x: -322, y: -12), 80, rgb(0.86, 0.16, 0.20), t, dress: true, arm: 0.8 + 0.5 * give) { envelope($0, CGPoint(x: 5, y: 0), 11) }
        person(c, CGPoint(x: -262, y: -10 - 4 * give), 52, .orange, t, child: true, left: true, arm: 1.3 + 0.4 * give)
    }
    // End: Lunar new year

    // MARK: - Spring days
    // Women's Day, St Patrick and Easter.
    private func tulip(_ c: GraphicsContext, _ at: CGPoint, _ h: Double, _ color: Color, _ sway: Double) {
        let x = at.x + sway, y = at.y - h, r = h * 0.13 + 3
        line(c, [(at.x, at.y), ((at.x + x) / 2 - 2, at.y - h * 0.5), (x, y)], rgb(0.26, 0.60, 0.34), 3)
        shape(c, [(at.x, at.y - h * 0.10), (at.x + r * 1.8, at.y - h * 0.52), (at.x + r * 0.5, at.y - h * 0.16)], rgb(0.26, 0.60, 0.34))
        oval(c, x, y, r * 1.8, r * 2, color)
        shape(c, [(x - r * 0.9, y), (x - r * 0.85, y - r * 1.5), (x - r * 0.3, y - r * 0.7), (x, y - r * 1.7), (x + r * 0.3, y - r * 0.7), (x + r * 0.85, y - r * 1.5), (x + r * 0.9, y)], color)
    }

    func womensDay(_ c: GraphicsContext, _ t: Double) {
        ground(c, rgb(0.24, 0.09, 0.22), 42)
        for (y, r) in [(-262.0, 44.0), (-160, 56)] {
            for n in 0..<13 {
                let a = Double(n) / 13 * 2 * .pi
                flower(c, CGPoint(x: -165 + cos(a) * r, y: y + sin(a) * r), 13, [rgb(1, 0.55, 0.74), rgb(1, 0.84, 0.36), rgb(0.80, 0.60, 1)][n % 3], Double(n) * 30 + 12 * sin(t * 1.3 + Double(n)))
            }
        }
        for (n, x) in [-30.0, -66, -100, -230, -262, -590, -624, -660, -694].enumerated() {
            tulip(c, CGPoint(x: x, y: -16), 62 + Double(n * 17 % 34), [.pink, .yellow, .purple, .red][n % 4], 4 * sin(t * 1.2 + Double(n)))
        }
        let give = 0.5 + 0.5 * sin(t)
        person(c, CGPoint(x: -500, y: -14), 100, rgb(0.28, 0.46, 0.84), t, arm: 0.9 + 0.5 * give) { bouquet($0, rgb(1, 0.55, 0.74)) }
        person(c, CGPoint(x: -424, y: -14), 96, rgb(0.86, 0.36, 0.72), t, dress: true, left: true, arm: 1 + 0.3 * give)
        person(c, CGPoint(x: -368, y: -14 - 2 * give), 92, rgb(1, 0.74, 0.30), t, dress: true, arm: 2.5 + 0.2 * sin(t * 3)) { bouquet($0, .yellow) }
        person(c, CGPoint(x: -318, y: -14), 96, rgb(0.38, 0.76, 0.72), t, dress: true, left: true, arm: 2.4 + 0.2 * sin(t * 3 + 1))
    }

    private func clover(_ c: GraphicsContext, _ at: CGPoint, _ r: Double, _ turn: Double, leaves: Int = 3) {
        var c = c
        c.translateBy(x: at.x, y: at.y)
        c.rotate(by: .degrees(turn))
        line(c, [(0, 0), (2, r * 1.9)], rgb(0.16, 0.50, 0.26), 2)
        for _ in 0..<leaves {
            for x in [-0.36, 0.36] { oval(c, x * r, -r * 0.78, r * 0.86, r * 0.95, rgb(0.24, 0.72, 0.36)) }
            shape(c, [(-r * 0.70, -r * 0.62), (r * 0.70, -r * 0.62), (0, 0)], rgb(0.24, 0.72, 0.36))
            c.rotate(by: .degrees(360 / Double(leaves)))
        }
    }

    func stPatrick(_ c: GraphicsContext, _ t: Double) {
        for (n, color) in [Color.red, .orange, .yellow, .green, .cyan, .blue, .purple].enumerated() {
            var arc = Path(); arc.addArc(center: CGPoint(x: -400, y: -20), radius: 262 - Double(n) * 11, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            c.stroke(arc, with: .color(color.opacity(0.34 + 0.08 * sin(t * 1.4 + Double(n) * 0.5))), lineWidth: 11)
        }
        ground(c, rgb(0.06, 0.30, 0.15), 46)
        flag(c, CGPoint(x: -545, y: -24), 170, 74, t, .ireland)
        flag(c, CGPoint(x: -96, y: -30), 200, 80, t + 1, .ireland)
        glow(c, CGPoint(x: -170, y: -84), 90, .yellow, 0.36 + 0.08 * sin(t * 2))
        for n in 0..<14 { dot(c, -206 + Double(n * 11 % 72), -84 - Double(n * 7 % 20), 8, n % 2 == 0 ? rgb(1, 0.82, 0.24) : rgb(0.94, 0.66, 0.14)) }
        oval(c, -170, -44, 104, 78, rgb(0.13, 0.14, 0.17))
        box(c, -222, -86, 104, 12, rgb(0.22, 0.23, 0.27), round: 6)
        for n in 0..<3 {
            let p = (t * 0.6 + Double(n) / 3).truncatingRemainder(dividingBy: 1)
            oval(c, -170 + (Double(n) - 1) * 40 * p, -96 - 70 * sin(p * .pi), 14 * abs(cos(t * 6 + Double(n))) + 2, 14, rgb(1, 0.84, 0.28).opacity(1 - p * 0.6))
        }
        for (n, x) in [-20.0, -262, -300, -470, -505, -610, -655, -700].enumerated() { clover(c, CGPoint(x: x, y: -40 - Double(n * 13 % 22)), 11 + Double(n % 3) * 3, 9 * sin(t * 1.3 + Double(n)), leaves: n == 2 ? 4 : 3) }
        for (n, x) in [-420.0, -365, -580].enumerated() {
            let foot = CGPoint(x: x, y: -12 - 9 * abs(sin(t * 3.4 + Double(n)))), left = n == 1
            person(c, foot, 66, n == 1 ? rgb(0.95, 0.60, 0.20) : rgb(0.16, 0.62, 0.32), t * 0.6 + Double(n), walks: true, dress: n == 1, child: true, left: left, arm: 2.2 + 0.4 * sin(t * 4))
            box(c, foot.x - 13, foot.y - 80, 26, 17, rgb(0.08, 0.42, 0.22), round: 2)
            box(c, foot.x - 13, foot.y - 68, 26, 5, rgb(1, 0.82, 0.28))
            box(c, foot.x - 20, foot.y - 64, 40, 4, rgb(0.08, 0.42, 0.22), round: 2)
        }
    }

    private func egg(_ c: GraphicsContext, _ at: CGPoint, _ h: Double, _ color: Color, _ trim: Color, _ turn: Double = 0) {
        var c = c
        c.translateBy(x: at.x, y: at.y)
        c.rotate(by: .degrees(turn))
        var shell = Path(); shell.move(to: CGPoint(x: 0, y: -h))
        shell.addCurve(to: .zero, control1: CGPoint(x: h * 0.48, y: -h * 0.92), control2: CGPoint(x: h * 0.62, y: 0))
        shell.addCurve(to: CGPoint(x: 0, y: -h), control1: CGPoint(x: -h * 0.62, y: 0), control2: CGPoint(x: -h * 0.48, y: -h * 0.92))
        c.fill(shell, with: .color(color))
        line(c, (0...6).map { (-h * 0.36 + Double($0) * h * 0.12, -h * ($0 % 2 == 0 ? 0.40 : 0.52)) }, trim, h * 0.06)
        for x in [-0.16, 0, 0.16] { dot(c, x * h, -h * 0.70, h * 0.045, trim) }
        for x in [-0.22, 0, 0.22] { dot(c, x * h, -h * 0.20, h * 0.05, trim) }
    }

    private func bunny(_ still: GraphicsContext, _ foot: CGPoint, _ h: Double, _ color: Color, _ t: Double) {
        var c = still
        let p = t.truncatingRemainder(dividingBy: 1)
        c.translateBy(x: foot.x, y: foot.y - h * 0.5 * max(0, sin(p * .pi)))
        c.scaleBy(x: h, y: h)
        let flop = 0.05 * sin(t * 2 * .pi)
        for x in [0.20, 0.33] {
            var ear = c; ear.translateBy(x: x, y: -0.72); ear.rotate(by: .radians(-0.18 - flop * 3))
            oval(ear, 0, -0.20, 0.13, 0.46, color); oval(ear, 0, -0.18, 0.06, 0.32, rgb(1, 0.70, 0.78))
        }
        dot(c, -0.36, -0.26, 0.11, .white)
        oval(c, -0.06, -0.28, 0.62, 0.48, color)
        dot(c, 0.27, -0.56, 0.21, color)
        dot(c, 0.34, -0.60, 0.035, .black)
        dot(c, 0.47, -0.54, 0.03, rgb(1, 0.50, 0.62))
        oval(c, -0.18, -0.05, 0.36, 0.12, color)
        oval(c, 0.18, -0.05, 0.18, 0.10, color)
    }

    func easter(_ c: GraphicsContext, _ wide: Double, _ t: Double) {
        ground(c, rgb(0.16, 0.42, 0.26), 50)
        for (n, e) in [(-60.0, 92.0, 6.0), (-140, 118, -5), (-216, 84, 8), (-470, 58, -9), (-640, 66, 7)].enumerated() {
            egg(c, CGPoint(x: e.0, y: -16), e.1, [rgb(1, 0.62, 0.76), rgb(0.56, 0.80, 1), rgb(1, 0.86, 0.46), rgb(0.72, 0.92, 0.62), rgb(0.80, 0.68, 1)][n], .white, e.2 + 4 * sin(t * 1.4 + Double(n)))
        }
        for (n, x) in [-20.0, -100, -180, -262, -420, -520, -590, -690, -730].enumerated() { tulip(c, CGPoint(x: x, y: -12), 34 + Double(n * 11 % 18), [.pink, .yellow, .purple][n % 3], 3 * sin(t * 1.3 + Double(n))) }
        for n in 0..<3 {
            bunny(c, CGPoint(x: -wide - 40 + (t * 44 + Double(n) * 96).truncatingRemainder(dividingBy: wide + 120), y: -8), 52, [.white, rgb(0.86, 0.72, 0.56), rgb(0.80, 0.82, 0.88)][n], t * 1.3 + Double(n) * 0.3)
        }
        for (n, x) in [-330.0, -300].enumerated() {
            let y = -22 - 3 * abs(sin(t * 5 + Double(n)))
            dot(c, x, y, 11, rgb(1, 0.86, 0.32)); dot(c, x + 7, y - 12, 8, rgb(1, 0.86, 0.32)); dot(c, x + 10, y - 14, 1.6, .black)
            shape(c, [(x + 14, y - 14), (x + 21, y - 11), (x + 14, y - 9)], .orange)
        }
        person(c, CGPoint(x: -382, y: -14), 62, rgb(1, 0.70, 0.80), t, dress: true, child: true, arm: 0.6 + 0.2 * sin(t * 2)) { hand in
            box(hand, -12, 6, 26, 14, rgb(0.72, 0.48, 0.24), round: 4)
            for (x, color) in [(-5.0, Color.cyan), (3, .yellow), (9, .pink)] { oval(hand, x, 5, 8, 11, color) }
        }
    }
    // End: Spring days

    // MARK: - Asian festivals
    // Songkran and Hung Kings.
    private func elephant(_ still: GraphicsContext, _ at: CGPoint, _ h: Double, _ t: Double) {
        var c = still
        c.translateBy(x: at.x, y: at.y)
        c.scaleBy(x: h, y: h)
        let skin = rgb(0.58, 0.64, 0.74), shade = rgb(0.46, 0.52, 0.63), gold = rgb(1, 0.80, 0.30)
        for (x, color) in [(-0.34, shade), (0.14, shade), (-0.46, skin), (0.02, skin)] { box(c, x, -0.40, 0.17, 0.40, color, round: 0.05) }
        oval(c, -0.16, -0.58, 0.92, 0.62, skin)
        line(c, [(-0.60, -0.62), (-0.68, -0.42 + 0.03 * sin(t * 3))], shade, 0.03)
        box(c, -0.38, -0.92, 0.40, 0.34, rgb(0.86, 0.16, 0.26), round: 0.06)
        line(c, [(-0.38, -0.62), (0.02, -0.62)], gold, 0.04)
        dot(c, 0.36, -0.78, 0.25, skin)
        let lift = 0.05 * sin(t * 1.6)
        line(c, [(0.54, -0.70), (0.68, -0.62), (0.80, -0.76), (0.82, -1.02 - lift)], skin, 0.12)
        shape(c, [(0.50, -0.62), (0.66, -0.50), (0.52, -0.54)], .white)
        oval(c, 0.22 + 0.02 * sin(t * 2.4), -0.76, 0.28, 0.42, shade)
        dot(c, 0.44, -0.84, 0.03, .black)
        dot(c, 0.40, -1.00, 0.05, gold)
        for n in 0..<16 {
            let p = (t * 0.9 + Double(n) / 16).truncatingRemainder(dividingBy: 1), side = Double(n % 5) - 1.5
            dot(c, 0.82 + side * 0.24 * p, -1.08 - lift - 1.1 * p + 1.5 * p * p, 0.028 * (1.2 - p * 0.5), rgb(0.62, 0.90, 1).opacity(1 - p * 0.7))
        }
    }

    func songkran(_ c: GraphicsContext, _ t: Double) {
        ground(c, rgb(0.05, 0.26, 0.32), 44)
        let gold = rgb(0.98, 0.76, 0.28), shade = rgb(0.80, 0.54, 0.16)
        for (x, h) in [(-660.0, 230.0), (-580, 160), (-735, 160)] {
            glow(c, CGPoint(x: x, y: -30 - h * 0.4), h * 0.6, gold, 0.20)
            for n in 0..<3 { let w = h * (0.52 - 0.09 * Double(n)); box(c, x - w / 2, -30 - h * 0.09 * Double(n + 1), w, h * 0.10, n % 2 == 0 ? shade : gold) }
            oval(c, x, -30 - h * 0.36, h * 0.30, h * 0.34, gold)
            shape(c, [(x - h * 0.09, -30 - h * 0.48), (x + h * 0.09, -30 - h * 0.48), (x, -30 - h)], gold)
            for n in 0..<4 { let w = h * (0.15 - 0.03 * Double(n)); box(c, x - w / 2, -30 - h * (0.52 + 0.08 * Double(n)), w, h * 0.018, shade) }
        }
        flag(c, CGPoint(x: -500, y: -26), 190, 80, t, .thailand)
        flag(c, CGPoint(x: -80, y: -26), 200, 70, t + 1, .thailand)
        elephant(c, CGPoint(x: -205, y: -16), 150, t)
        for (n, x) in [-460.0, -372, -420, -320].enumerated() {
            let left = n % 2 == 1, aim = left ? -1.0 : 1.0
            person(c, CGPoint(x: x, y: -10 - 4 * abs(sin(t * 3 + Double(n)))), n > 1 ? 54 : 78, [.pink, .yellow, .mint, .orange][n], t, dress: n == 1, child: n > 1, left: left, arm: 1.5 + 0.1 * sin(t * 4)) { hand in
                box(hand, -2, -6, 20, 8, n % 2 == 0 ? .green : .orange, round: 3)
                box(hand, 2, 0, 5, 9, n % 2 == 0 ? .green : .orange, round: 2)
            }
            for k in 0..<8 {
                let p = (t * 1.3 + Double(k) / 8 + Double(n) * 0.2).truncatingRemainder(dividingBy: 1), h = n > 1 ? 54.0 : 78
                dot(c, x + aim * (h * 0.5 + 62 * p), -10 - h * 0.72 + 34 * p * p, 3.4 - 1.4 * p, rgb(0.62, 0.90, 1).opacity(1 - p * 0.6))
            }
        }
    }

    func hungKings(_ c: GraphicsContext, _ wide: Double, _ t: Double) {
        let bronze = rgb(0.86, 0.58, 0.24), at = CGPoint(x: -165, y: -205)
        glow(c, at, 190, bronze, 0.30 + 0.05 * sin(t))
        dot(c, at.x, at.y, 128, rgb(0.42, 0.25, 0.10))
        for r in [128.0, 112, 88, 62, 38] { c.stroke(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)), with: .color(bronze), lineWidth: 2.4) }
        var disc = c
        disc.translateBy(x: at.x, y: at.y)
        disc.rotate(by: .degrees(t * 5))
        for n in 0..<14 {
            let a = Double(n) / 14 * 2 * .pi
            shape(disc, [(cos(a - 0.17) * 10, sin(a - 0.17) * 10), (cos(a) * 36, sin(a) * 36), (cos(a + 0.17) * 10, sin(a + 0.17) * 10)], bronze)
        }
        dot(disc, 0, 0, 11, bronze)
        for n in 0..<10 {
            var bird = disc; bird.rotate(by: .degrees(Double(n) * 36)); bird.translateBy(x: 0, y: -75)
            shape(bird, [(-15, 3), (0, -5), (20, -2), (3, 4)], bronze); shape(bird, [(-3, 0), (-9, -10), (6, -2)], bronze)
        }
        for n in 0..<36 { let a = Double(n) / 36 * 2 * .pi; dot(disc, cos(a) * 100, sin(a) * 100, 3.4, bronze) }
        shape(c, [(-880, 0), (-700, -120), (-640, -140), (-580, -120), (-400, 0)], rgb(0.10, 0.26, 0.15))
        ground(c, rgb(0.16, 0.24, 0.12), 42)
        for n in 0..<9 { let w = 74 - Double(n) * 3; box(c, -640 - w / 2, -22 - Double(n) * 11, w, 8, rgb(0.66, 0.58, 0.48).opacity(0.85)) }
        house(c, CGPoint(x: -640, y: -118), 128)
        for x in [-745.0, -535] { flag(c, CGPoint(x: x, y: -66), 130, 56, t + x) }
        for n in 0..<3 { glow(c, CGPoint(x: -640 + 8 * sin(t + Double(n)), y: -118 - 60 * (t * 0.25 + Double(n) / 3).truncatingRemainder(dividingBy: 1)), 16, .white, 0.22) }
        for n in 0..<5 {
            let x = -wide - 40 + (t * 22 + Double(n) * 58).truncatingRemainder(dividingBy: wide + 120)
            person(c, CGPoint(x: x, y: -8), 64, [rgb(0.90, 0.20, 0.18), rgb(1, 0.76, 0.24), rgb(0.26, 0.52, 0.86), rgb(0.90, 0.20, 0.18), rgb(0.96, 0.94, 0.88)][n], t * 0.6 + Double(n) * 0.4, walks: true, dress: n % 2 == 1, arm: n == 0 ? 2.2 : 1.4) { hand in
                if n == 0 { flag(hand, .zero, 40, 30, t) } else if n % 2 == 0 { cake(hand, CGPoint(x: 6, y: 2), 16) } else { bouquet(hand, .yellow) }
            }
        }
    }
    // End: Asian festivals

    // MARK: - Family days
    // Mother's Day, Children's Day, lamps and Diwali.
    func mothersDay(_ c: GraphicsContext, _ t: Double) {
        symbol(c, "heart.fill", CGPoint(x: -165, y: -215), 200, .pink, 0.20, 0, beat(t))
        words(c, "Mom", -165, -222, 48 * beat(t), rgb(1, 0.90, 0.92).opacity(0.9), .heavy)
        ground(c, rgb(0.25, 0.12, 0.13), 44)
        house(c, CGPoint(x: -650, y: -40), 160)
        for (n, x) in [-26.0, -64, -104, -146, -190, -232, -520, -552].enumerated() { rose(c, CGPoint(x: x, y: -14), 62 + Double(n * 19 % 40), [rgb(1, 0.62, 0.70), rgb(1, 0.84, 0.66), .white][n % 3], 4 * sin(t * 1.2 + Double(n))) }
        let hug = 0.5 + 0.5 * sin(t * 1.2)
        person(c, CGPoint(x: -400, y: -14), 112, rgb(0.96, 0.52, 0.58), t, dress: true, arm: 0.7 + 0.3 * hug)
        person(c, CGPoint(x: -338, y: -12 - 5 * hug), 62, rgb(0.36, 0.66, 0.96), t, child: true, left: true, arm: 1.9 + 0.3 * hug) { bouquet($0, rgb(1, 0.46, 0.58)) }
        person(c, CGPoint(x: -456, y: -12 - 5 * (1 - hug)), 56, rgb(1, 0.80, 0.36), t, dress: true, child: true, arm: 1.7 + 0.3 * hug) { gift($0, CGPoint(x: 4, y: 7), 18, rgb(0.70, 0.52, 1), .white) }
        for n in 0..<4 {
            let p = (t * 0.25 + Double(n) / 4).truncatingRemainder(dividingBy: 1)
            symbol(c, "heart.fill", CGPoint(x: -398 + 26 * sin(t + Double(n) * 2), y: -135 - 90 * p), 20, .pink, sin(p * .pi) * 0.9, 0, 0.6 + 0.6 * p)
        }
    }

    func childrensDay(_ c: GraphicsContext, _ wide: Double, _ t: Double) {
        let sun = CGPoint(x: -110, y: -290)
        glow(c, sun, 130, .yellow, 0.42)
        for n in 0..<12 { let a = Double(n) * .pi / 6 + t * 0.2; line(c, [(sun.x + cos(a) * 56, sun.y + sin(a) * 56), (sun.x + cos(a) * 74, sun.y + sin(a) * 74)], rgb(1, 0.84, 0.34), 6) }
        dot(c, sun.x, sun.y, 44, rgb(1, 0.84, 0.34))
        for x in [-14.0, 14] { dot(c, sun.x + x, sun.y - 6, 4, rgb(0.52, 0.30, 0.08)) }
        var smile = Path(); smile.addArc(center: CGPoint(x: sun.x, y: sun.y + 2), radius: 20, startAngle: .degrees(20), endAngle: .degrees(160), clockwise: false)
        c.stroke(smile, with: .color(rgb(0.52, 0.30, 0.08)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        for n in 0..<3 {
            let x = -wide - 80 + (t * 12 + Double(n) * 340).truncatingRemainder(dividingBy: wide + 200), y = -325 + Double(n) * 34
            for (dx, r) in [(-26.0, 17.0), (0, 25), (28, 18)] { dot(c, x + dx, y, r, .white.opacity(0.22)) }
        }
        ground(c, rgb(0.14, 0.46, 0.28), 48)
        for (n, x) in [-600.0, -470].enumerated() {
            let hand = CGPoint(x: x + 16, y: -62), top = CGPoint(x: x + 70 + 22 * sin(t * 0.9 + Double(n) * 2), y: -235 - Double(n) * 34 + 12 * sin(t * 1.4 + Double(n)))
            line(c, [(hand.x, hand.y), ((hand.x + top.x) / 2 + 12, (hand.y + top.y) / 2 + 14), (top.x, top.y)], .white.opacity(0.5), 1)
            shape(c, [(top.x, top.y - 34), (top.x + 25, top.y), (top.x, top.y + 38), (top.x - 25, top.y)], n == 0 ? .red : .purple)
            shape(c, [(top.x, top.y - 34), (top.x + 25, top.y), (top.x, top.y)], .yellow); shape(c, [(top.x, top.y + 38), (top.x - 25, top.y), (top.x, top.y)], .cyan)
            line(c, (0...8).map { k in (top.x + 7 * sin(t * 4 + Double(k)), top.y + 38 + Double(k) * 7) }, .yellow, 3)
            person(c, CGPoint(x: x, y: -12), 60, n == 0 ? .orange : .pink, t, dress: n == 1, child: true, arm: 2.0)
        }
        let tilt = 0.20 * sin(t * 1.8), pivot = CGPoint(x: -285, y: -46)
        shape(c, [(pivot.x, pivot.y), (pivot.x - 18, -12), (pivot.x + 18, -12)], rgb(1, 0.76, 0.26))
        for (m, shirt) in [(-1.0, Color.cyan), (1.0, .yellow)] {
            person(c, CGPoint(x: pivot.x + m * 70 * cos(tilt), y: pivot.y + m * 70 * sin(tilt) + 12), 56, shirt, t, dress: m > 0, child: true, left: m > 0, arm: 1.3)
        }
        line(c, [(pivot.x - 88 * cos(tilt), pivot.y - 88 * sin(tilt)), (pivot.x + 88 * cos(tilt), pivot.y + 88 * sin(tilt))], rgb(0.94, 0.30, 0.34), 8)
        person(c, CGPoint(x: -110, y: -12 - 14 * abs(sin(t * 3))), 60, .mint, t, child: true, arm: 2.4) { hand in for (n, color) in [Color.red, .yellow, .cyan].enumerated() { var b = hand; b.translateBy(x: Double(n) * 13 - 6, y: 0); balloon(b, color, t + Double(n)) } }
        let ball = CGPoint(x: -52, y: -24 - 58 * abs(sin(t * 2.4)))
        dot(c, ball.x, ball.y, 13, .white); oval(c, ball.x, ball.y, 10, 26, .red)
    }

    private func lamp(_ c: GraphicsContext, _ at: CGPoint, _ w: Double, _ t: Double) {
        let tall = w * (0.72 + 0.10 * sin(t * 9) * sin(t * 5))
        glow(c, CGPoint(x: at.x, y: at.y - w * 0.6), w * 1.7, .orange, 0.42)
        for (scale, color) in [(1.0, rgb(1, 0.52, 0.12)), (0.55, rgb(1, 0.92, 0.50))] {
            var flame = Path(); flame.move(to: CGPoint(x: at.x, y: at.y - w * 0.22))
            flame.addQuadCurve(to: CGPoint(x: at.x + 1.5 * sin(t * 7), y: at.y - w * 0.22 - tall * scale), control: CGPoint(x: at.x - w * 0.34 * scale, y: at.y - w * 0.40))
            flame.addQuadCurve(to: CGPoint(x: at.x, y: at.y - w * 0.22), control: CGPoint(x: at.x + w * 0.34 * scale, y: at.y - w * 0.40))
            c.fill(flame, with: .color(color))
        }
        var bowl = Path(); bowl.move(to: CGPoint(x: at.x - w * 0.6, y: at.y - w * 0.30)); bowl.addQuadCurve(to: CGPoint(x: at.x + w * 0.6, y: at.y - w * 0.30), control: CGPoint(x: at.x, y: at.y - w * 0.12))
        bowl.addQuadCurve(to: CGPoint(x: at.x - w * 0.6, y: at.y - w * 0.30), control: CGPoint(x: at.x, y: at.y + w * 0.44))
        c.fill(bowl, with: .color(rgb(0.76, 0.34, 0.16)))
        for x in [-0.25, 0, 0.25] { dot(c, at.x + x * w, at.y - w * 0.10, w * 0.05, rgb(1, 0.82, 0.32)) }
    }

    func diwali(_ c: GraphicsContext, _ t: Double) {
        for (n, b) in [(-520.0, -300.0, 74.0), (-400, -250, 54), (-690, -290, 60)].enumerated() { burst(c, CGPoint(x: b.0, y: b.1), b.2, 18, [.yellow, .pink, .cyan][n], t / 3.3 + Double(n) * 0.33) }
        let at = CGPoint(x: -165, y: -215), petals: [Color] = [rgb(1, 0.36, 0.56), rgb(1, 0.72, 0.20), rgb(0.36, 0.82, 0.76), rgb(0.70, 0.44, 1)]
        glow(c, at, 180, .orange, 0.24 + 0.05 * sin(t * 1.5))
        for (ring, r) in [124.0, 92, 60, 32].enumerated() {
            var c = c
            c.translateBy(x: at.x, y: at.y)
            c.rotate(by: .degrees(t * (ring % 2 == 0 ? 6 : -8)))
            for _ in 0..<12 { oval(c, 0, -r + 12, r * 0.34, 34, petals[ring].opacity(0.80)); dot(c, 0, -r + 6, 3, .white.opacity(0.9)); c.rotate(by: .degrees(30)) }
        }
        dot(c, at.x, at.y, 15, rgb(1, 0.86, 0.36))
        let wall = rgb(0.32, 0.14, 0.40)
        box(c, -760, -120, 260, 100, wall)
        for (x, r) in [(-630.0, 46.0), (-715, 27), (-545, 27)] {
            oval(c, x, -122 - r * 0.6, r * 2, r * 1.9, rgb(0.46, 0.22, 0.54))
            shape(c, [(x - r * 0.35, -122 - r * 1.4), (x + r * 0.35, -122 - r * 1.4), (x, -122 - r * 2.2)], rgb(0.46, 0.22, 0.54))
            dot(c, x, -122 - r * 2.25, 3.5, rgb(1, 0.82, 0.32))
        }
        for n in 0..<5 {
            let x = -735 + Double(n) * 52
            box(c, x - 13, -78, 26, 58, rgb(1, 0.74, 0.30).opacity(0.75 + 0.2 * sin(t * 3 + Double(n))), round: 0); dot(c, x, -78, 13, rgb(1, 0.74, 0.30).opacity(0.75 + 0.2 * sin(t * 3 + Double(n))))
        }
        ground(c, rgb(0.20, 0.08, 0.20), 42)
        flag(c, CGPoint(x: -790, y: -24), 185, 78, t, .india)
        flag(c, CGPoint(x: -350, y: -24), 170, 58, t + 1, .india)
        for (n, x) in [-440.0, -370, -405].enumerated() {
            person(c, CGPoint(x: x, y: -12), n == 2 ? 54 : 84, [rgb(1, 0.56, 0.16), rgb(0.94, 0.24, 0.54), rgb(0.32, 0.78, 0.70)][n], t, dress: n == 1, child: n == 2, left: n == 1, arm: 1.9 + 0.4 * sin(t * 2.4 + Double(n))) { hand in
                line(hand, [(0, 0), (12, -12)], .gray, 1.6)
                for k in 0..<9 { let a = Double(k) * 0.7 + t * 5, r = 7 + 6 * abs(sin(t * 11 + Double(k))); line(hand, [(12, -12), (12 + cos(a) * r, -12 + sin(a) * r)], rgb(1, 0.90, 0.52), 1.3) }
            }
        }
        for n in 0..<9 { lamp(c, CGPoint(x: -28 - Double(n) * 31, y: -10 - Double(n % 2) * 9), 20, t + Double(n) * 1.7) }
        for x in [-490.0, -540, -590, -640] { lamp(c, CGPoint(x: x, y: -10), 20, t + x) }
    }
    // End: Family days

    // MARK: - Autumn
    // Day of the Dead and Thanksgiving.
    private func skull(_ still: GraphicsContext, _ at: CGPoint, _ r: Double, _ t: Double, _ tint: Color) {
        var c = still
        c.translateBy(x: at.x, y: at.y)
        c.rotate(by: .degrees(5 * sin(t * 1.3)))
        let bone = rgb(0.98, 0.96, 0.92), dark = rgb(0.14, 0.06, 0.14)
        for n in 0..<7 { let a = .pi * (1.12 + Double(n) * 0.127); flower(c, CGPoint(x: cos(a) * r * 1.0, y: sin(a) * r * 1.0 - r * 0.1), r * 0.27, n % 2 == 0 ? .orange : rgb(1, 0.30, 0.48), Double(n) * 25) }
        dot(c, 0, -r * 0.1, r * 0.92, bone)
        box(c, -r * 0.5, r * 0.35, r, r * 0.72 + r * 0.05 * sin(t * 5), bone, round: r * 0.22)
        for m in [-1.0, 1.0] {
            for n in 0..<8 { let a = Double(n) * .pi / 4; dot(c, m * r * 0.38 + cos(a) * r * 0.25, sin(a) * r * 0.25, r * 0.09, tint) }
            dot(c, m * r * 0.38, 0, r * 0.23, dark)
            dot(c, m * r * 0.38, 0, r * 0.07, rgb(1, 0.76, 0.24).opacity(0.6 + 0.4 * sin(t * 3)))
            dot(c, m * r * 0.66, r * 0.42, r * 0.06, tint)
        }
        shape(c, [(0, r * 0.22), (-r * 0.11, r * 0.46), (r * 0.11, r * 0.46)], dark)
        line(c, [(-r * 0.40, r * 0.70), (r * 0.40, r * 0.70)], dark, r * 0.04)
        for n in 0..<6 { line(c, [(-r * 0.36 + Double(n) * r * 0.144, r * 0.60), (-r * 0.36 + Double(n) * r * 0.144, r * 0.82)], dark, r * 0.035) }
        c.fill(star(CGPoint(x: 0, y: -r * 0.55), r * 0.20), with: .color(tint))
    }

    func muertos(_ c: GraphicsContext, _ wide: Double, _ t: Double) {
        for n in 0..<Int(wide / 62) {
            let x = -40 - Double(n) * 62, y = -330 + 10 * sin(Double(n) * 0.9) + 3 * sin(t * 2 + Double(n)), color = [Color.pink, .cyan, .orange, .purple, .green][n % 5]
            line(c, [(x - 31, y - 2), (x + 31, y - 2)], .white.opacity(0.5), 1)
            shape(c, [(x - 25, y), (x + 25, y), (x + 25, y + 32), (x + 12, y + 40), (x, y + 32), (x - 12, y + 40), (x - 25, y + 32)], color.opacity(0.80))
            c.fill(star(CGPoint(x: x, y: y + 17), 9), with: .color(holiday.base))
            for dx in [-16.0, 16] { dot(c, x + dx, y + 9, 3, holiday.base); dot(c, x + dx, y + 25, 3, holiday.base) }
        }
        glow(c, CGPoint(x: -165, y: -165), 190, .orange, 0.30)
        ground(c, rgb(0.24, 0.07, 0.18), 44)
        flag(c, CGPoint(x: -720, y: -24), 185, 80, t, .mexico)
        flag(c, CGPoint(x: -84, y: -24), 235, 74, t + 1, .mexico)
        skull(c, CGPoint(x: -170, y: -150), 78, t, rgb(0.94, 0.24, 0.58))
        skull(c, CGPoint(x: -300, y: -70), 36, t + 1, rgb(0.20, 0.70, 0.78))
        for (n, x) in [-60.0, -96, -136, -178, -220, -258, -340, -560, -600, -640].enumerated() { flower(c, CGPoint(x: x, y: -24 - Double(n % 3) * 8), 17, n % 2 == 0 ? rgb(1, 0.56, 0.10) : rgb(1, 0.74, 0.16), Double(n) * 21 + 5 * sin(t + Double(n))) }
        for x in [-374.0, -536, -664] {
            box(c, x - 5, -48, 10, 38, rgb(0.98, 0.94, 0.84), round: 2)
            lamp(c, CGPoint(x: x, y: -44), 13, t + x)
        }
        for (n, x) in [-478.0, -420].enumerated() {
            let foot = CGPoint(x: x, y: -12 - 5 * abs(sin(t * 3.2 + Double(n)))), left = n == 1, h = 96.0
            person(c, foot, h, n == 0 ? rgb(0.16, 0.16, 0.22) : rgb(0.92, 0.16, 0.46), t, dress: n == 1, left: left, arm: n == 0 ? 1.0 + 0.25 * sin(t * 9) : 2.3 + 0.3 * sin(t * 3))
            let head = CGPoint(x: foot.x, y: foot.y - h * 0.82)
            dot(c, head.x, head.y, h * 0.12, rgb(0.98, 0.96, 0.92))
            for m in [-1.0, 1.0] { dot(c, head.x + m * 4.4, head.y - 1, 3, .black) }
            line(c, [(head.x - 5, head.y + 6), (head.x + 5, head.y + 6)], .black, 1.4)
            if n == 0 {
                oval(c, head.x, head.y - 10, 58, 11, rgb(0.86, 0.64, 0.30)); oval(c, head.x, head.y - 17, 24, 20, rgb(0.86, 0.64, 0.30)); box(c, head.x - 12, head.y - 15, 24, 3.4, .red)
                oval(c, foot.x + 8, foot.y - 46, 26, 22, rgb(0.74, 0.42, 0.18)); oval(c, foot.x + 20, foot.y - 52, 18, 16, rgb(0.74, 0.42, 0.18)); line(c, [(foot.x + 24, foot.y - 54), (foot.x + 50, foot.y - 70)], rgb(0.44, 0.24, 0.12), 4.5); dot(c, foot.x + 12, foot.y - 48, 4, .black)
            } else {
                for k in 0..<5 { flower(c, CGPoint(x: head.x - 12 + Double(k) * 6, y: head.y - 11 - 3 * sin(Double(k) / 4 * .pi)), 6, k % 2 == 0 ? .red : .orange, 0) }
            }
        }
    }

    func thanksgiving(_ c: GraphicsContext, _ t: Double) {
        for (n, tree) in [(-70.0, 250.0), (-760, 210), (-330, 150)].enumerated() {
            let h = tree.1, sway = 3 * sin(t * 0.9 + Double(n))
            line(c, [(tree.0, -24), (tree.0 + sway * 0.4, -h * 0.6)], rgb(0.36, 0.20, 0.11), h * 0.07)
            for (k, p) in [(-0.22, 0.60, 0.22), (0.22, 0.62, 0.22), (0, 0.84, 0.24), (-0.10, 0.70, 0.22), (0.12, 0.74, 0.20)].enumerated() {
                dot(c, tree.0 + p.0 * h + sway, -p.1 * h, p.2 * h, [rgb(0.88, 0.40, 0.12), rgb(0.96, 0.62, 0.16), rgb(0.80, 0.24, 0.12), rgb(0.94, 0.52, 0.14), rgb(0.86, 0.34, 0.12)][k])
            }
        }
        ground(c, rgb(0.30, 0.15, 0.07), 46)
        house(c, CGPoint(x: -630, y: -40), 150)
        flag(c, CGPoint(x: -520, y: -26), 195, 88, t, .usa)
        let bird = CGPoint(x: -205, y: -66 - 3 * abs(sin(t * 3))), fan = 1 + 0.05 * sin(t * 2.2)
        for n in 0..<11 {
            var feather = c
            feather.translateBy(x: bird.x, y: bird.y)
            feather.rotate(by: .degrees((-80 + Double(n) * 16) * fan))
            oval(feather, 0, -62, 25, 76, [rgb(0.82, 0.28, 0.12), rgb(0.94, 0.58, 0.16), rgb(0.58, 0.26, 0.12)][n % 3])
            oval(feather, 0, -86, 13, 18, rgb(1, 0.86, 0.52))
        }
        for x in [-12.0, 12] { line(c, [(bird.x + x, bird.y + 30), (bird.x + x, -14), (bird.x + x + 8, -14)], .orange, 4) }
        oval(c, bird.x, bird.y + 4, 78, 78, rgb(0.46, 0.25, 0.13))
        oval(c, bird.x, bird.y + 12, 48, 50, rgb(0.62, 0.38, 0.20))
        let nod = 4 * sin(t * 3)
        dot(c, bird.x + nod, bird.y - 44, 19, rgb(0.52, 0.30, 0.16))
        for x in [-7.0, 7] { dot(c, bird.x + nod + x, bird.y - 48, 5, .white); dot(c, bird.x + nod + x, bird.y - 48, 2.4, .black) }
        shape(c, [(bird.x + nod - 6, bird.y - 41), (bird.x + nod + 6, bird.y - 41), (bird.x + nod, bird.y - 31)], .orange)
        oval(c, bird.x + nod + 6, bird.y - 27, 7, 17, .red)
        box(c, bird.x + nod - 13, bird.y - 84, 26, 22, rgb(0.14, 0.12, 0.15)); box(c, bird.x + nod - 20, bird.y - 64, 40, 5, rgb(0.14, 0.12, 0.15), round: 2); box(c, bird.x + nod - 13, bird.y - 70, 26, 5, rgb(1, 0.80, 0.30))
        for (x, r) in [(-108.0, 27.0), (-62, 20), (-298, 18)] {
            box(c, x - r * 0.1, -14 - r * 1.75, r * 0.2, r * 0.4, rgb(0.32, 0.50, 0.20))
            for (dx, w) in [(-0.5, 0.95), (0.5, 0.95), (0, 0.9)] { oval(c, x + dx * r, -14 - r * 0.72, w * r * 1.1, r * 1.45, dx == 0 ? rgb(0.98, 0.52, 0.14) : rgb(0.86, 0.40, 0.09)) }
        }
        let cheer = 0.5 + 0.5 * sin(t * 1.6)
        for (n, p) in [(-468.0, 92.0), (-352, 88), (-438, 56), (-384, 54)].enumerated() {
            person(c, CGPoint(x: p.0, y: -12), p.1, [rgb(0.24, 0.44, 0.70), rgb(0.78, 0.26, 0.22), rgb(0.96, 0.70, 0.22), rgb(0.42, 0.64, 0.36)][n], t, dress: n % 2 == 1, child: n > 1, left: n % 2 == 1, arm: 1.1 + 0.5 * cheer) { hand in
                if n == 0 { oval(hand, 8, 0, 30, 9, rgb(0.90, 0.72, 0.44)); oval(hand, 8, -3, 24, 8, rgb(0.86, 0.42, 0.14)) }
            }
        }
    }
    // End: Autumn
}
// End: HolidayScene
#endif
