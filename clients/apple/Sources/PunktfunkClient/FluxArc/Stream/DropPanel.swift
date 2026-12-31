#if os(macOS)
import AppKit
import PunktfunkKit
import PunktfunkShared
import SwiftUI

// MARK: - Bubble
// Floating drop panels with their own window and animation. Links: Side.swift.
struct Bubble<S: Shape>: ViewModifier {
    let shape: S

    func body(content: Content) -> some View {
        if #available(macOS 26, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            content.background(.regularMaterial, in: shape)
        }
    }
}

extension EnvironmentValues {
    @Entry var inDropPanel = false
}

private final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    var onEscape: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onEscape?() } else { super.keyDown(with: event) }
    }

    override func cancelOperation(_ sender: Any?) { onEscape?() }
}

@MainActor
final class DropPanel: NSObject, ObservableObject, NSWindowDelegate {
    enum Side { case left, right }

    @Published var isOpen = false
    private(set) var anchor = Alignment.topLeading
    private let least: CGFloat
    private let share: CGFloat
    private var width: CGFloat
    private let side: Side
    private var panel: NSPanel?
    private var outside: Any?
    private var resized: NSObjectProtocol?
    private var onHidden: ((Bool) -> Void)?
    private var onClose: (() -> Void)?

    init(width: CGFloat, share: CGFloat = 0, side: Side) {
        self.width = width
        self.least = width
        self.share = share
        self.side = side
    }

    func toggle<Content: View>(
        _ content: @autoclosure () -> Content, onHidden: ((Bool) -> Void)? = nil,
        onClose: (() -> Void)? = nil
    ) {
        if panel != nil { return close() }
        guard let parent = NSApp.keyWindow ?? NSApp.mainWindow else { return }
        let host = parent.parent ?? parent
        let frame = place(on: host)
        let panel = KeyPanel(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.onEscape = { [weak self] in self?.close() }
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.collectionBehavior = [.fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: content())
        panel.setFrame(frame, display: false)
        panel.delegate = self
        panel.contentView?.wantsLayer = true
        panel.contentView?.layoutSubtreeIfNeeded()
        host.addChildWindow(panel, ordered: .above)
        panel.makeKeyAndOrderFront(nil)
        self.panel = panel
        isOpen = true
        slide(open: true)
        outside = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
            [weak self, weak host] event in
            MainActor.assumeIsolated { if event.window === host { self?.close() } }
            return event
        }
        resized = NotificationCenter.default.addObserver(
            forName: NSWindow.didResizeNotification, object: host, queue: .main
        ) { [weak self, weak host] _ in
            MainActor.assumeIsolated { if let self, let host { self.panel?.setFrame(self.place(on: host), display: true) } }
        }
        self.onHidden = onHidden
        self.onClose = onClose
    }

    private func place(on host: NSWindow) -> NSRect {
        width = max(least, min(host.frame.width * share, 760))
        var x = host.frame.minX
        anchor = .topLeading
        if side == .right {
            x = host.frame.maxX
            if let screen = host.screen, x + width > screen.visibleFrame.maxX {
                x = host.frame.maxX - width
                anchor = .topTrailing
            }
        }
        return NSRect(x: x, y: host.frame.minY, width: width, height: max(host.frame.height - 52, 520))
    }

    func close() {
        guard let panel, isOpen else { return }
        isOpen = false
        slide(open: false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { panel.close() }
    }

    private func slide(open: Bool) {
        guard let view = panel?.contentView, let layer = view.layer else { return }
        let small: CGFloat = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 1 : 0.94
        let x = anchor == .topTrailing ? view.bounds.maxX : view.bounds.minX
        let y = view.bounds.maxY
        let shrunk = CGAffineTransform(translationX: x * (1 - small), y: y * (1 - small)).scaledBy(x: small, y: small)

        let grow = open ? CASpringAnimation(perceptualDuration: 0.32, bounce: 0.12) : CABasicAnimation()
        grow.keyPath = "transform"
        let ends = [CATransform3DMakeAffineTransform(shrunk), CATransform3DIdentity]
        grow.fromValue = open ? ends[0] : ends[1]
        grow.toValue = open ? ends[1] : ends[0]
        if let spring = grow as? CASpringAnimation { grow.duration = spring.settlingDuration } else { grow.duration = 0.18 }
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = open ? 0 : 1
        fade.toValue = open ? 1 : 0
        fade.duration = open ? 0.16 : 0.18
        for animation in [grow, fade] {
            animation.isRemovedOnCompletion = open
            animation.fillMode = open ? .backwards : .forwards
            layer.add(animation, forKey: animation.keyPath)
        }
    }

    func windowDidChangeOcclusionState(_ notification: Notification) {
        guard let panel else { return }
        onHidden?(!panel.occlusionState.contains(.visible))
    }

    func windowWillClose(_ notification: Notification) {
        if let panel {
            panel.parent?.removeChildWindow(panel)
            panel.contentView = nil
        }
        if let outside { NSEvent.removeMonitor(outside) }
        outside = nil
        if let resized { NotificationCenter.default.removeObserver(resized) }
        resized = nil
        panel = nil
        isOpen = false
        onClose?()
    }
}
// End: Bubble

// MARK: - DropSheet
// Sheet style content inside a drop panel.
struct DropSheet<Content: View>: View {
    @ObservedObject var panel: DropPanel
    let title: String
    let symbol: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            header
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Self.steady(RoundedRectangle(cornerRadius: 26, style: .continuous)))
        .padding(12)
        .onExitCommand { panel.close() }
    }

    private var header: some View {
        HStack {
            Label(title, systemImage: symbol).font(.headline)
            Spacer()
            Button { panel.close() } label: {
                Image(systemName: "xmark").font(.system(size: 11, weight: .bold))
                    .frame(width: 24, height: 24).contentShape(Circle())
            }
            .buttonStyle(.plain)
            .modifier(Bubble(shape: Circle()))
            .padStop(radius: 12)
            .accessibilityLabel("Close")
        }
        .padding([.horizontal, .top], 14)
    }

    @ViewBuilder private static func steady<S: InsettableShape>(_ shape: S) -> some View {
        let sheet = ZStack {
            shape.fill(.regularMaterial)
            shape.fill(.black.opacity(0.35))
            shape.strokeBorder(.white.opacity(0.14))
        }
        if #available(macOS 15, *) { sheet.materialActiveAppearance(.active) } else { sheet }
    }
}
// End: DropSheet

// MARK: - SettingsPanel
// Settings shown as a drop panel. Links: MacAppearance.swift, SettingsView.swift, L10n.swift.
@MainActor
final class SettingsPanel {
    static let shared = SettingsPanel()
    private let drop = DropPanel(width: 580, share: 0.46, side: .left)

    func toggle() {
        drop.toggle(SettingsDrop(panel: drop))
    }
}

private struct SettingsDrop: View {
    let panel: DropPanel

    var body: some View {
        DropSheet(panel: panel, title: String(localized: L10n.hostsOpenSettings), symbol: "gearshape") {
            SettingsView()
                .environment(\.inDropPanel, true)
                .modifier(MacTint())
                .font(.geist(13, relativeTo: .body))
                .clipShape(RoundedRectangle(cornerRadius: 20))
        }
        .preferredColorScheme(.dark)
    }
}
// End: SettingsPanel
#endif
