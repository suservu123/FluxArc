import PunktfunkKit
import SwiftUI
#if os(macOS)

/// Where the Mac window points: the host grid or the library.
enum MacDestination: Hashable {
    case hosts
    case library
}

extension EnvironmentValues {
    @Entry var libraryLaunchPoint: Binding<CGPoint>? = nil
}

struct MacShellView<Hosts: View>: View {
    @ObservedObject var store: HostStore
    @Binding var selection: MacDestination
    let hosts: Hosts
    let onLaunch: (LibraryTarget, String) -> Void
    let onConnectShelf: (LibraryTarget) -> Void
    let onConnectHost: (StoredHost) -> Void
    var wake: ((StoredHost, @escaping () -> Void) -> Void)? = nil
    var isDialing: () -> Bool = { false }
    #if DEBUG
    /// Shot harness: a canned catalog for the Library row.
    var libraryShotPhase: ShotLibraryPhase?
    #endif

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var launchPoint = CGPoint.zero
    private var theme = ShownTheme()

    private func origin(in size: CGSize) -> UnitPoint {
        guard launchPoint != .zero, size.width > 0, size.height > 0 else { return .center }
        return UnitPoint(x: min(1, max(0, launchPoint.x / size.width)),
                         y: min(1, max(0, launchPoint.y / size.height)))
    }

    private var leave: AnyTransition {
        reduceMotion ? .identity : .asymmetric(
            insertion: .identity, removal: .opacity.animation(.smooth(duration: 0.2).delay(0.04)))
    }

    private var library: some View {
        #if DEBUG
        LibraryTabView(
            store: store, onLaunch: onLaunch, onConnectShelf: onConnectShelf,
            onConnectHost: onConnectHost, showHosts: { selection = .hosts },
            wake: wake, shotPhase: libraryShotPhase)
        #else
        LibraryTabView(
            store: store, onLaunch: onLaunch, onConnectShelf: onConnectShelf,
            onConnectHost: onConnectHost, showHosts: { selection = .hosts },
            wake: wake)
        #endif
    }

    var body: some View {
        GeometryReader { geometry in
            let anchor = origin(in: geometry.size)
            ZStack {
                if selection == .hosts {
                    hosts
                        .environment(\.libraryLaunchPoint, $launchPoint)
                        .modifier(PageArrival())
                        .transition(leave)
                } else {
                    library
                        .overlay(alignment: .top) {
                            LinearGradient(colors: [theme.base.opacity(0.95), theme.base.opacity(0)],
                                           startPoint: .top, endPoint: .bottom)
                                .frame(height: geometry.safeAreaInsets.top + 14)
                                .offset(y: -geometry.safeAreaInsets.top)
                                .allowsHitTesting(false)
                        }
                        .zIndex(1)
                        .modifier(PageArrival(scale: 0.96, anchor: anchor))
                        .transition(leave)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .coordinateSpace(name: "fluxHostWindow")
            .animation(reduceMotion ? nil : .smooth(duration: 0.32),
                       value: selection)
            .scrollContentBackground(.hidden)
        }
        .toolbar { MacTabsToolbar(selection: $selection) }
        .task { TailnetModel.shared.launch() }
        .frame(minWidth: 700, minHeight: 480)
        .dsWindowBackdrop()
        .toolbarBackground(.hidden, for: .windowToolbar)
        .background { WindowBase(color: theme.base) }
        .modifier(MacTint())
        .overlay { FluxLaunchReveal() }
        .background { CouchSwitch() }
        .onAppear {
            PadPointer.shared.back = {
                guard let window = NSApp.keyWindow else { return false }
                if window.identifier?.rawValue.contains("Settings") == true {
                    window.performClose(nil)
                    return true
                }
                guard window === NSApp.mainWindow else { return false }
                guard selection == .library else {
                    return window.styleMask.contains(.fullScreen) && !isDialing()
                }
                selection = .hosts
                return true
            }
        }
        .onChange(of: selection) { _, page in PadStops.turn(to: page == .library ? "library" : "hosts") }
        .preferredColorScheme(.dark)
        .focusedSceneValue(
            \.macNavigation,
            MacNavigation(showHosts: { selection = .hosts }, showLibrary: { selection = .library }))
    }
}

private struct PageArrival: ViewModifier {
    var scale: CGFloat = 1
    var anchor = UnitPoint.center
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let settled = shown || reduceMotion
        content
            .opacity(settled ? 1 : 0)
            .scaleEffect(settled ? 1 : scale, anchor: anchor)
            .onAppear {
                DispatchQueue.main.async { withAnimation(.smooth(duration: 0.28)) { shown = true } }
            }
    }
}

private struct WindowBase: NSViewRepresentable {
    let color: Color

    final class Probe: NSView {
        var color = NSColor.black { didSet { paint() } }
        override func viewDidMoveToWindow() { paint() }
        private func paint() {
            window?.backgroundColor = color
            window?.titlebarAppearsTransparent = true
        }
    }

    func makeNSView(context: Context) -> Probe { Probe() }
    func updateNSView(_ view: Probe, context: Context) { view.color = NSColor(color) }
}

/// The window's navigation acts, published for the View menu.
struct MacNavigation {
    var showHosts: () -> Void
    var showLibrary: () -> Void
}

private struct MacNavigationKey: FocusedValueKey {
    typealias Value = MacNavigation
}

extension FocusedValues {
    var macNavigation: MacNavigation? {
        get { self[MacNavigationKey.self] }
        set { self[MacNavigationKey.self] = newValue }
    }
}

struct MacNavigationCommands: Commands {
    @FocusedValue(\.macNavigation) private var navigation

    var body: some Commands {
        CommandGroup(before: .sidebar) {
            Button(L10n.appleMenuHosts) { navigation?.showHosts() }
                .keyboardShortcut("1", modifiers: .command)
                .disabled(navigation == nil)
            Divider()
        }
    }
}
#endif

private struct MacTabsToolbar: ToolbarContent {
    @Binding var selection: MacDestination

    private var back: some View {
        Button {
            selection = .hosts
        } label: {
            Label(L10n.hostsTab, systemImage: "chevron.left").padStop(radius: 12)
        }
        .help(Text(L10n.hostsTab))
    }

    var body: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            if selection == .library { back }
        }
    }
}
