#if os(macOS)
import SwiftUI
import ImageIO
import UniformTypeIdentifiers
import PunktfunkKit
import PunktfunkShared

// MARK: - MacTheme
// Themes, accent colours and the Appearance settings. Links: HolidayLook.swift, DesignSystem.swift,
// Holiday.swift.
enum MacTheme: String, CaseIterable {
    case midnight = "Midnight Blue", oled = "OLED Black", frost = "Frosted Glass"
    case graphite = "Graphite", aurora = "Aurora", ocean = "Deep Ocean", dusk = "Dusk"
    var base: Color {
        switch self {
        case .midnight: Color(red: 0.035, green: 0.051, blue: 0.105)
        case .oled: .black
        case .frost: Color(red: 0.11, green: 0.16, blue: 0.23)
        case .graphite: Color(red: 0.075, green: 0.078, blue: 0.086)
        case .aurora: Color(red: 0.022, green: 0.070, blue: 0.078)
        case .ocean: Color(red: 0.016, green: 0.063, blue: 0.125)
        case .dusk: Color(red: 0.085, green: 0.042, blue: 0.090)
        }
    }

    var glow: (top: Color, bottom: Color)? {
        switch self {
        case .midnight, .oled, .frost: nil
        case .graphite: (.white.opacity(0.07), .white.opacity(0.03))
        case .aurora: (Color(red: 0.16, green: 0.86, blue: 0.60).opacity(0.24),
                       Color(red: 0.42, green: 0.36, blue: 0.98).opacity(0.22))
        case .ocean: (Color(red: 0.10, green: 0.56, blue: 0.98).opacity(0.28),
                      Color(red: 0.08, green: 0.82, blue: 0.82).opacity(0.14))
        case .dusk: (Color(red: 0.95, green: 0.34, blue: 0.52).opacity(0.24),
                     Color(red: 1.00, green: 0.56, blue: 0.24).opacity(0.17))
        }
    }
}

enum MacAccent: String, CaseIterable {
    case iris = "Iris", sky = "Sky", mint = "Mint", rose = "Rose", amber = "Amber"
    var color: Color {
        switch self {
        case .iris: DS.accent
        case .sky: .cyan
        case .mint: .mint
        case .rose: Color(red: 1, green: 0.43, blue: 0.62)
        case .amber: .orange
        }
    }
}

struct MacTint: ViewModifier {
    // Link: "clone.accent" is also used in DesignSystem.swift.
    @AppStorage("clone.accent") private var accent = MacAccent.iris
    func body(content: Content) -> some View { content.tint(accent.color) }
}

private struct SwatchHover: ViewModifier {
    @State private var over = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(over && !reduceMotion ? 1.3 : 1)
            .overlay(Circle().strokeBorder(.white.opacity(over ? 0.85 : 0), lineWidth: 2).padding(-5))
            .animation(.spring(response: 0.24, dampingFraction: 0.55), value: over)
            .onHover { over = $0 }
    }
}

struct AppearanceSection: View {
    // Link: "clone.theme" is also used in HolidayLook.swift.
    @AppStorage("clone.theme") private var theme = MacTheme.midnight
    @AppStorage("clone.accent") private var accent = MacAccent.iris
    // Link: "fluxarc.holiday" is also used in HolidayLook.swift.
    @AppStorage("fluxarc.holiday") private var holiday = ShownTheme.none
    // Link: "fluxarc.holidayAuto" is also used in HolidayLook.swift.
    @AppStorage("fluxarc.holidayAuto") private var holidayAuto = true
    private var shown = ShownTheme()

    private var shownHoliday: Binding<String> {
        Binding {
            shown.holiday?.rawValue ?? ShownTheme.none
        } set: { name in
            holiday = name
            if name == ShownTheme.none, HolidayClock.shared.today != nil { holidayAuto = false }
        }
    }

    var body: some View {
        Section("Appearance") {
            Picker("Theme", selection: $theme) {
                ForEach(MacTheme.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.settingBadge("moon.stars.fill", .indigo)
            Toggle(isOn: $holidayAuto) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Apply holiday themes automatically")
                    Text("The window dresses up on a holiday, then your theme returns.")
                        .font(.geist(11.5, relativeTo: .footnote)).foregroundStyle(.secondary)
                }
            }.settingBadge("calendar", .red)
            Picker(selection: shownHoliday) {
                Text(ShownTheme.none).tag(ShownTheme.none)
                Divider()
                ForEach(Holiday.allCases, id: \.rawValue) { Text($0.rawValue).tag($0.rawValue) }
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Holiday theme")
                    Text("Keep one on every day, or None to use the theme above.")
                        .font(.geist(11.5, relativeTo: .footnote)).foregroundStyle(.secondary)
                }
            }.settingBadge("gift.fill", .pink)
            LabeledContent("Accent") {
                HStack(spacing: 8) {
                    ForEach(MacAccent.allCases, id: \.self) { item in
                        Button { accent = item } label: {
                            Circle().fill(item.color).frame(width: 21, height: 21)
                                .overlay {
                                    if accent == item {
                                        Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.black)
                                    }
                                }
                        }
                        .buttonStyle(.plain).modifier(SwatchHover())
                        .help(item.rawValue).accessibilityLabel(item.rawValue)
                        .accessibilityAddTraits(item == accent ? .isSelected : [])
                    }
                }
            }.settingBadge("paintpalette.fill", .pink)
        }
    }
}
// End: MacTheme

// MARK: - HostWallpapers
// Background of the window and hosts. Links: PictureEnlarger.swift.
@MainActor @Observable final class HostWallpapers {
    static let shared = HostWallpapers()
    private var cache: [UUID: NSImage] = [:]
    private var loaded: Set<UUID> = []
    private func file(_ id: UUID) -> URL {
        URL.applicationSupportDirectory.appending(path: "HostArt/\(id.uuidString).jpg")
    }
    func image(_ id: UUID) -> NSImage? { cache[id] }
    func load(_ id: UUID) async {
        guard loaded.insert(id).inserted else { return }
        let url = file(id)
        let data = await Task.detached(priority: .utility) { try? Data(contentsOf: url) }.value
        if cache[id] == nil, let data { cache[id] = NSImage(data: data) }
    }
    func remove(_ id: UUID) throws {
        try FileManager.default.removeItem(at: file(id))
        cache[id] = nil
    }
    func choose(_ id: UUID, url: URL) async throws {
        let destination = file(id)
        let limit = 1440
        let data = try await Task.detached(priority: .utility) {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: limit]
            let result = NSMutableData()
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary),
                  let dst = CGImageDestinationCreateWithData(result, UTType.jpeg.identifier as CFString, 1, nil)
            else { throw CocoaError(.fileReadCorruptFile) }
            CGImageDestinationAddImage(dst, PictureEnlarger.enlarge(cg, longSide: limit) ?? cg, nil)
            guard CGImageDestinationFinalize(dst) else { throw CocoaError(.fileWriteUnknown) }
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try (result as Data).write(to: destination, options: .atomic)
            return result as Data
        }.value
        cache[id] = NSImage(data: data)
    }
}

@MainActor @Observable final class Ambience {
    static let shared = Ambience()
    var color: Color?

    func take(_ image: NSImage) {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
        var pixel = [UInt8](repeating: 0, count: 4)
        guard let context = CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }
        context.interpolationQuality = .medium
        context.draw(cg, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        let mean = NSColor(
            deviceRed: CGFloat(pixel[0]) / 255, green: CGFloat(pixel[1]) / 255, blue: CGFloat(pixel[2]) / 255, alpha: 1)
        color = Color(
            hue: mean.hueComponent, saturation: min(1, mean.saturationComponent * 1.4),
            brightness: max(0.65, mean.brightnessComponent))
    }
}

struct HostSky: View {
    let id: UUID
    let hover: Bool

    static func hue(_ id: UUID) -> Color {
        let hues: [Color] = [.cyan, .indigo, .pink, .mint, .orange, .purple, .blue]
        return hues[(Int(id.uuid.15) + Int(id.uuid.0)) % hues.count]
    }

    var body: some View {
        GeometryReader { g in
            Color.white.opacity(hover ? 0.08 : 0.04)
                .overlay(RadialGradient(
                    colors: [Self.hue(id).opacity(hover ? 0.34 : 0.1), .clear],
                    center: .topLeading, startRadius: 0, endRadius: g.size.width * 0.9))
        }
    }
}
// End: HostWallpapers
#endif
