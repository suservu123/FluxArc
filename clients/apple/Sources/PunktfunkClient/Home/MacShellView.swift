// macOS host grid and per-host library share a persistent toolbar.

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
    #if DEBUG
    /// Shot harness: a canned catalog for the Library row.
    var libraryShotPhase: ShotLibraryPhase?
    #endif

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var launchPoint = CGPoint.zero

    private func origin(in size: CGSize) -> UnitPoint {
        guard launchPoint != .zero, size.width > 0, size.height > 0 else { return .center }
        return UnitPoint(x: min(1, max(0, launchPoint.x / size.width)),
                         y: min(1, max(0, launchPoint.y / size.height)))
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
                        .transition(reduceMotion ? .identity : .opacity
                            .combined(with: .scale(scale: 1.045, anchor: anchor)))
                } else {
                    library
                        .zIndex(1)
                        .transition(reduceMotion ? .identity : .opacity
                            .combined(with: .scale(scale: 0.89, anchor: anchor))
                            .combined(with: .offset(y: 12)))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .coordinateSpace(name: "fluxHostWindow")
            .animation(reduceMotion ? nil : .smooth(duration: 0.34, extraBounce: 0.035),
                       value: selection)
            .scrollContentBackground(.hidden)
        }
        .toolbar { MacTabsToolbar(selection: $selection) }
        .task { TailnetModel.shared.launch() }
        .frame(minWidth: 700, minHeight: 480)
        .dsWindowBackdrop()
        // Covers scroll under the title bar in the library, so it needs a backing there.
        .toolbarBackground(selection == .library ? .visible : .hidden, for: .windowToolbar)
        .modifier(MacTint())
        .overlay { FluxLaunchReveal() }
        .background { CouchSwitch() }
        .onAppear {
            PadPointer.shared.back = {
                // Settings ignores Esc: B closes it.
                if let window = NSApp.keyWindow, window.identifier?.rawValue.contains("Settings") == true {
                    window.performClose(nil)
                    return true
                }
                // A popover or sheet is its own key window: that one gets Esc instead.
                guard selection == .library, NSApp.keyWindow === NSApp.mainWindow else { return false }
                PadStops.clear()
                selection = .hosts
                return true
            }
        }
        .preferredColorScheme(.dark)
        .focusedSceneValue(
            \.macNavigation,
            MacNavigation(showHosts: { selection = .hosts }, showLibrary: { selection = .library }))
    }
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

/// Return to Hosts from the View menu.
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

/// Window navigation and Tailscale controls.
private struct MacTabsToolbar: ToolbarContent {
    @Binding var selection: MacDestination

    /// Hosts is the window; a host opens its library, and this takes you back.
    private var back: some View {
        Button {
            selection = .hosts
        } label: {
            Label(L10n.hostsTab, systemImage: "chevron.left")
        }
        .help(Text(L10n.hostsTab))
    }

    var body: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            if selection == .library { back }
        }
    }
}
