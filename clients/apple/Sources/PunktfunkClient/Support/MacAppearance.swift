#if os(macOS)
import SwiftUI
import ImageIO
import UniformTypeIdentifiers
import PunktfunkKit

enum MacTheme: String, CaseIterable {
    case midnight = "Midnight Blue", oled = "OLED Black", frost = "Frosted Glass"
    var base: Color {
        switch self {
        case .midnight: Color(red: 0.035, green: 0.051, blue: 0.105)
        case .oled: .black
        case .frost: Color(red: 0.11, green: 0.16, blue: 0.23)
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
    @AppStorage("clone.accent") private var accent = MacAccent.iris
    func body(content: Content) -> some View { content.tint(accent.color) }
}

/// The picture behind the whole window, kept like a host's background under a fixed id.
enum MacWallpaper {
    static let id = UUID(uuid: (0xF1, 0x0A, 0xAC, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1))
}

/// A colour dot grows, ringed by a glass-like rim, under the pointer.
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
    @State private var picking = false
    @State private var failed = false
    @AppStorage("clone.theme") private var theme = MacTheme.midnight
    @AppStorage("clone.accent") private var accent = MacAccent.iris
    var body: some View {
        Section("Appearance") {
            Picker("Theme", selection: $theme) {
                ForEach(MacTheme.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.settingBadge("moon.stars.fill", .indigo)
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
            LabeledContent("Window background") {
                HStack(spacing: 8) {
                    Button("Choose…") { picking = true }
                    if HostWallpapers.shared.image(MacWallpaper.id) != nil {
                        Button("Reset") {
                            do { try HostWallpapers.shared.remove(MacWallpaper.id) } catch { failed = true }
                        }
                    }
                }
            }
            .settingBadge("photo.fill", .teal)
            .fileImporter(isPresented: $picking, allowedContentTypes: [.image]) { result in
                guard case .success(let url) = result else { return }
                Task {
                    do { try await HostWallpapers.shared.choose(MacWallpaper.id, url: url) }
                    catch { failed = true }
                }
            }
            .alert("Couldn’t update the background", isPresented: $failed) { Button("OK") {} }
        }
    }
}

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
        let data = try await Task.detached(priority: .utility) {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 1440]
            let result = NSMutableData()
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary),
                  let dst = CGImageDestinationCreateWithData(result, UTType.jpeg.identifier as CFString, 1, nil)
            else { throw CocoaError(.fileReadCorruptFile) }
            CGImageDestinationAddImage(dst, cg, nil)
            guard CGImageDestinationFinalize(dst) else { throw CocoaError(.fileWriteUnknown) }
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try (result as Data).write(to: destination, options: .atomic)
            return result as Data
        }.value
        cache[id] = NSImage(data: data)
    }
}

struct HostSky: View {
    let id: UUID
    let hover: Bool
    @AppStorage("clone.accent") private var accent = MacAccent.iris
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        GeometryReader { g in
            ZStack {
                if let art = HostWallpapers.shared.image(id) {
                    Image(nsImage: art).resizable().scaledToFill()
                        .frame(width: g.size.width, height: g.size.height).clipped()
                        .scaleEffect(hover && !reduced ? 1.035 : 1)
                } else {
                    let n = Int(id.uuid.15) + Int(id.uuid.0)
                    let hues: [Color] = [.cyan, .indigo, .pink, .mint, .orange, .purple, .blue]
                    let tint = hues[n % hues.count]
                    LinearGradient(colors: [accent.color.opacity(0.46), tint.opacity(0.88)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    Canvas { context, size in
                        let w = size.width, h = size.height
                        let seed = Double(n) * 2.39
                        let diameter = h * (0.28 + Double(n % 4) * 0.07)
                        let sun = CGRect(x: w * (0.62 + Double(n % 5) * 0.045),
                                         y: h * (0.08 + Double(n % 3) * 0.05), width: diameter, height: diameter)
                        context.fill(Path(ellipseIn: sun), with: .linearGradient(
                            Gradient(colors: [.white.opacity(0.9), tint.opacity(0.05)]),
                            startPoint: CGPoint(x: sun.midX, y: sun.minY), endPoint: CGPoint(x: sun.midX, y: sun.maxY)))
                        for i in 0..<4 {
                            var ridge = Path()
                            ridge.move(to: CGPoint(x: 0, y: h))
                            for j in 0...80 {
                                let t = Double(j) / 80
                                let phase = seed + Double(i) * 2.1
                                let y = 0.39 + Double(i) * 0.11 + 0.12 * sin(t * 7 + phase) + 0.045 * cos(t * 21 + phase)
                                ridge.addLine(to: CGPoint(x: w * t, y: h * y))
                            }
                            ridge.addLine(to: CGPoint(x: w, y: h))
                            context.fill(ridge, with: .color(DS.background.opacity(0.25 + Double(i) * 0.13)))
                        }
                    }
                }
                LinearGradient(colors: [.black.opacity(0.82), .black.opacity(0.08)], startPoint: .leading, endPoint: .trailing)
                LinearGradient(colors: [.clear, .black.opacity(0.64)], startPoint: .top, endPoint: .bottom)
                if hover { LinearGradient(colors: [.white.opacity(0.1), .clear], startPoint: .topLeading, endPoint: .bottomTrailing) }
            }
        }
        .task(id: id) { await HostWallpapers.shared.load(id) }
        .allowsHitTesting(false)
    }
}
#endif
