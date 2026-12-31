#if os(macOS)
import AppKit
import PunktfunkKit
import SwiftUI

// MARK: - PadKeyboard
// On-screen keyboard window driven by the controller. Links: PadPointer.swift, PadStops.swift.
@MainActor
final class PadKeyboard: ObservableObject {
    static let shared = PadKeyboard()

    enum Key: Hashable { case text(String), shift, space, delete, done }

    static let rows: [[Key]] = ["1234567890", "qwertyuiop", "asdfghjkl-", "zxcvbnm._@"]
        .map { $0.map { .text(String($0)) } } + [[.shift, .text(":"), .text("/"), .space, .delete, .done]]

    @Published private(set) var row = 1
    @Published private(set) var column = 0
    @Published private(set) var shift = false
    private var panel: NSPanel?
    private var monitor: Any?
    private weak var field: NSTextView?

    func attach() { PadPointer.shared.typing = { [weak self] in self?.take($0) ?? false } }

    private var isOpen: Bool {
        guard panel != nil else { return false }
        if field == nil || field !== NSApp.keyWindow?.firstResponder { close() }
        return panel != nil
    }

    private func take(_ ask: PadTyping) -> Bool {
        switch ask {
        case .isOpen: return isOpen
        case .open: open()
        case .close: close()
        case .press: press(Self.rows[row][column])
        case .delete: press(.delete)
        case .space: press(.space)
        case let .move(direction): move(direction)
        }
        return true
    }

    private func move(_ direction: PadStopMath.Direction) {
        let count = Self.rows[row].count
        switch direction {
        case .left: column = (column + count - 1) % count
        case .right: column = (column + 1) % count
        case .up, .down:
            let next = (row + (direction == .up ? Self.rows.count - 1 : 1)) % Self.rows.count
            column = column * Self.rows[next].count / count
            row = next
        }
    }

    func press(_ key: Key) {
        guard let field else { return close() }
        switch key {
        case let .text(text):
            field.insertText(shift ? text.uppercased() : text, replacementRange: field.selectedRange())
            shift = false
        case .space: field.insertText(" ", replacementRange: field.selectedRange())
        case .delete: field.deleteBackward(nil)
        case .shift: shift.toggle()
        case .done: close()
        }
    }

    private func open() {
        guard panel == nil, let window = NSApp.keyWindow, let field = window.firstResponder as? NSTextView,
              field.isEditable else { return }
        self.field = field
        (row, column, shift) = (1, 0, false)
        let panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.contentView = NSHostingView(rootView: PadKeyboardView(keyboard: self))
        let size = panel.contentView?.fittingSize ?? .zero
        let caret = window.convertToScreen(field.convert(field.bounds, to: nil))
        let room = (window.screen ?? NSScreen.main)?.visibleFrame ?? window.frame
        let below = caret.minY - size.height - 24
        panel.setFrame(CGRect(
            x: min(max(caret.midX - size.width / 2, room.minX + 8), room.maxX - size.width - 8),
            y: below > room.minY ? below : min(caret.maxY + 24, room.maxY - size.height),
            width: size.width, height: size.height), display: true)
        window.addChildWindow(panel, ordered: .above)
        self.panel = panel
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            MainActor.assumeIsolated { self?.close() }
            return event
        }
    }

    private func close() {
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
        if let panel {
            panel.parent?.removeChildWindow(panel)
            panel.close()
        }
        panel = nil
        field = nil
    }
}
// End: PadKeyboard

// MARK: - PadKeyboardView
// Its keys. Links: DesignSystem.swift.
private struct PadKeyboardView: View {
    @ObservedObject var keyboard: PadKeyboard

    var body: some View {
        VStack(spacing: 6) {
            ForEach(PadKeyboard.rows.indices, id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(PadKeyboard.rows[row].indices, id: \.self) { column in
                        cap(PadKeyboard.rows[row][column],
                            chosen: row == keyboard.row && column == keyboard.column)
                    }
                }
            }
            Text(verbatim: "A  type     X  delete     Y  space     B  close")
                .font(.geist(11, relativeTo: .caption)).opacity(0.7).padding(.top, 2)
        }
        .foregroundStyle(.white)
        .padding(14)
        .frame(width: 520)
        .glassBackground(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(6)
        .environment(\.colorScheme, .dark)
    }

    private func cap(_ key: PadKeyboard.Key, chosen: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return Button { keyboard.press(key) } label: {
            label(key)
                .font(.geist(16, .medium, relativeTo: .body))
                .frame(maxWidth: .infinity, minHeight: 38)
                .background(shape.fill(chosen ? AnyShapeStyle(DS.accentStrong) : AnyShapeStyle(.white.opacity(0.08))))
                .overlay(shape.strokeBorder(.white.opacity(chosen ? 0.9 : 0.1), lineWidth: chosen ? 2 : 0.5))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private func label(_ key: PadKeyboard.Key) -> some View {
        switch key {
        case let .text(text): Text(verbatim: keyboard.shift ? text.uppercased() : text)
        case .shift: Image(systemName: keyboard.shift ? "shift.fill" : "shift")
        case .space: Image(systemName: "space")
        case .delete: Image(systemName: "delete.left")
        case .done: Image(systemName: "checkmark")
        }
    }
}
// End: PadKeyboardView
#endif
