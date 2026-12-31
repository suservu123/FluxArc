#if DEBUG && os(macOS)
import AppKit
import GameController
import PunktfunkKit
import SwiftUI

// MARK: - ShotPadShell
// Walks through the app as a controller would, to test the interface. Links: PadStops.swift,
// ShotPadDemo.swift, PadPointer.swift, ShotFilm.swift.
struct ShotPadShell: View {
    @StateObject private var store = ShotMock.hostStore()
    @StateObject private var model = SessionModel()
    @StateObject private var discovery = ShotMock.discovery()
    @State private var selection = MacDestination.hosts
    @State private var adding = false
    @State private var pairing: StoredHost?

    var body: some View {
        MacShellView(
            store: store, selection: $selection,
            hosts: HomeView(
                store: store, model: model, discovery: discovery,
                showAddHost: $adding, pairingTarget: $pairing,
                speedTestTarget: .constant(nil),
                libraryTarget: Binding(get: { nil }, set: { if $0 != nil { selection = .library } }),
                connect: { host, _ in ShotPadWalk.say("connect \(host.displayName)") },
                connectDiscovered: { ShotPadWalk.say("connect discovered \($0.name)") },
                onPaired: { _, _ in }, onLaunchTitle: { _, _ in }, onConnectShelf: { _ in },
                wake: { ShotPadWalk.say("wake \($0.displayName)") }),
            onLaunch: { _, title in ShotPadWalk.say("launch \(title)") },
            onConnectShelf: { _ in ShotPadWalk.say("connect shelf") },
            onConnectHost: { ShotPadWalk.say("connect host \($0.displayName)") },
            libraryShotPhase: .catalog(ShotMock.games, running: ["steam:starfall"]))
            .onChange(of: selection) { ShotPadWalk.say("page \(selection)") }
            .task { await ShotPadWalk.run() }
    }
}

@MainActor
extension NSApplication {
    @objc fileprivate var shotKeyWindow: NSWindow? { PadMouse.frontToBack.first {
        $0.canBecomeKey && !NSStringFromClass(type(of: $0)).contains("ToolbarFullScreen")
    } }
    @objc fileprivate var shotMainWindow: NSWindow? { PadMouse.frontToBack.first { $0.canBecomeMain } }
    @objc fileprivate var shotIsActive: Bool { true }

    fileprivate static func pretendActive() {
        for (real, shot) in [(#selector(getter: keyWindow), #selector(getter: shotKeyWindow)),
                             (#selector(getter: mainWindow), #selector(getter: shotMainWindow)),
                             (#selector(getter: isActive), #selector(getter: shotIsActive))] {
            guard let a = class_getInstanceMethod(NSApplication.self, real),
                  let b = class_getInstanceMethod(NSApplication.self, shot) else { continue }
            method_exchangeImplementations(a, b)
        }
        if let a = class_getInstanceMethod(NSWindow.self, #selector(getter: NSWindow.isKeyWindow)),
           let b = class_getInstanceMethod(NSWindow.self, #selector(getter: NSWindow.shotIsKeyWindow)) {
            method_exchangeImplementations(a, b)
        }
        for name in ["_hasActiveAppearance", "_hasActiveControls", "hasKeyAppearance", "hasMainAppearance", "_hasKeyAppearance", "_hasMainAppearance"] {
            guard let method = class_getInstanceMethod(NSWindow.self, Selector((name))) else { continue }
            let yes: @convention(block) (NSWindow) -> Bool = { _ in true }
            method_setImplementation(method, imp_implementationWithBlock(yes))
        }
    }
}

extension NSWindow {
    @objc fileprivate var shotIsKeyWindow: Bool { NSApp.keyWindow === self }
}

@MainActor
enum ShotPadWalk {
    static func say(_ line: String) {
        print(line)
        fflush(stdout)
    }

    static func run() async {
        guard let pad = GCController.withExtendedGamepad().extendedGamepad else { return say("no pad") }
        NSApplication.pretendActive()
        PadMouse.virtual = .zero
        PadPointer.shared.simulated = pad
        PadPointer.shared.start()
        PadKeyboard.shared.attach()
        await wait(1200)
        raiseTitleBar()
        say("ready")
        let lines = AsyncStream<String> { stream in
            Thread.detachNewThread {
                while let line = readLine() { stream.yield(line) }
                stream.finish()
            }
        }
        for await line in lines {
            let words = line.split(separator: " ").map(String.init)
            guard let verb = words.first else { continue }
            await act(verb, Array(words.dropFirst()), pad)
        }
        exit(0)
    }

    private static func raiseTitleBar() {
        guard let root = NSApp.mainWindow?.contentView?.superview,
              let bar = root.subviews.first(where: { NSStringFromClass(type(of: $0)).contains("TitlebarContainer") })
        else { return }
        root.addSubview(bar, positioned: .above, relativeTo: nil)
    }

    private static func open(_ name: String, _ args: [String] = []) {
        let page: AnyView
        switch name {
        case "host":
            page = AnyView(NavigationStack { ShotMock.hostPage(ShotMock.battlestationID) }.frame(width: 620, height: 700))
        case "pair":
            page = AnyView(PairSheet(
                host: ShotMock.host, shotPIN: "418 306", shotClientName: ShotMock.clientDeviceName,
                onPaired: { _ in say("paired") }))
        case "unlock":
            page = AnyView(UnlockPromptView(ask: UnlockAsk(
                hostName: ShotMock.host.displayName, profileName: "Mia", pin: true, error: nil,
                switchTitle: L10n.unlockWithBiometry(method: Biometry.faceID.name)) { _ in say("unlock") }))
        case "trust":
            page = AnyView(TrustCardView(
                fingerprint: ShotMock.fingerprint, onCancel: { say("cancel") }, onTrust: { say("trust") },
                onPairInstead: { say("pair instead") }).frame(width: 560, height: 420))
        case "speed":
            page = AnyView(NavigationStack { SpeedTestView(host: ShotMock.host, startsOnAppear: false) }
                .frame(width: 520, height: 620))
        case "profiles":
            let json = #"[{"id":"a","display_name":"Mia"},{"id":"b","display_name":"Leo"}]"#
            let rows = (try? JSONDecoder().decode([ListedProfile].self, from: Data(json.utf8))) ?? []
            page = AnyView(ProfilePickerView(ask: ProfileAsk(
                host: ShotMock.host, content: .choose(rows, saved: "a", gone: nil), connects: true,
                pick: { _ in say("picked") })))
        case "profiles-failed":
            page = AnyView(ProfilePickerView(ask: ProfileAsk(
                host: ShotMock.host, content: .failed, pick: { _ in say("picked") })))
        case "test": page = AnyView(ControllerTestView())
        case "airdrop":
            let states: [(AirRadio.Permission, AirRadioChannel.State)] = [
                (.off, .idle), (.oldHelper, .idle), (.needsApproval, .idle), (.failed, .idle),
                (.allowed, .idle), (.allowed, .paused), (.allowed, .waiting), (.allowed, .noHelper),
                (.allowed, .pauseFailed), (.allowed, .restoreFailed)]
            page = AnyView(Form {
                ForEach(states.indices, id: \.self) { i in
                    AirDropStatus(wanted: true, permission: states[i].0, radio: states[i].1).map { AirDropStatusLine(status: $0) {} }
                }
            }.formStyle(.grouped).frame(width: args.first.flatMap(Double.init) ?? 640, height: 760))
        default: return say("? \(name)")
        }
        let window = NSWindow(contentViewController: NSHostingController(rootView: page))
        window.isReleasedWhenClosed = false
        window.title = name
        window.center()
        window.makeKeyAndOrderFront(nil)
        opened.append(window)
    }
    private static var opened: [NSWindow] = []

    private static func wait(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }

    private static func press(_ button: GCControllerButtonInput) async {
        button.setValue(1)
        await wait(50)
        button.setValue(0)
        await wait(60)
    }

    private static func act(_ verb: String, _ args: [String], _ pad: GCExtendedGamepad) async {
        let numbers = args.compactMap(Double.init)
        switch verb {
        case "up": await dpad(pad, 0, 1)
        case "down": await dpad(pad, 0, -1)
        case "left": await dpad(pad, -1, 0)
        case "right": await dpad(pad, 1, 0)
        case "a": await press(pad.buttonA)
        case "b": await press(pad.buttonB)
        case "x": await press(pad.buttonX)
        case "y": await press(pad.buttonY)
        case "hold" where args.count == 1:
            pad.buttonB.setValue(1)
            await wait(Int(args[0]) ?? 2600)
            pad.buttonB.setValue(0)
            await wait(300)
            say("testing \(PadPointer.shared.pageTesting)")
        case "text": say("text \((NSApp.keyWindow?.firstResponder as? NSTextView)?.string ?? "-")")
        case "glass":
            for window in PadMouse.frontToBack {
                var found: [String: Int] = [:]
                func count(_ view: NSView) {
                    let name = String(describing: type(of: view))
                    if name.contains("Glass") || name.contains("VisualEffect") { found[name.components(separatedBy: "<")[0], default: 0] += 1 }
                    view.subviews.forEach(count)
                }
                (window.contentView?.superview).map(count)
                say("glass \(type(of: window)) opaque=\(window.isOpaque) \(found)")
            }
        case "stick" where numbers.count == 3:
            pad.leftThumbstick.setValueForXAxis(Float(numbers[0]), yAxis: Float(numbers[1]))
            await wait(Int(numbers[2]))
            pad.leftThumbstick.setValueForXAxis(0, yAxis: 0)
        case "wait": await wait(Int(numbers.first ?? 500))
        case "size" where numbers.count == 2:
            guard let window = NSApp.mainWindow ?? NSApp.windows.first(where: \.isVisible) else { return }
            window.collectionBehavior = [.stationary, .canJoinAllSpaces, .ignoresCycle]
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
            window.setFrame(CGRect(x: window.frame.minX, y: window.frame.maxY - numbers[1],
                                   width: numbers[0], height: numbers[1]), display: true)
        case "full": NSApp.mainWindow?.toggleFullScreen(nil)
        case "state": state()
        case "windows":
            for window in NSApp.windows { say("  \(type(of: window)) visible=\(window.isVisible) \(window.frame) \(window.title)") }
        case "hit":
            guard let mouse = PadMouse.virtual, let window = PadMouse.frontToBack.first(where: { $0.frame.contains(mouse) }),
                  let root = window.contentView?.superview else { return }
            let point = window.convertPoint(fromScreen: mouse)
            var view = root.hitTest(root.superview?.convert(point, from: nil) ?? point)
            say("hit at \(point) in \(type(of: window)) key=\(window.isKeyWindow)")
            say("  root \(type(of: root)): " + root.subviews.map { "\(type(of: $0)) \($0.frame) hidden=\($0.isHidden) alpha=\($0.alphaValue)" }.joined(separator: " | "))
            var chain = PadStops.debugSelected as? NSView
            while let next = chain { say("  sel \(type(of: next)) \(next.frame) hid=\(next.isHidden)"); chain = next.superview }
            while let next = view, next !== root { say("  \(type(of: next)) \(next.frame)"); view = next.superview }
        case "mouse" where numbers.count == 2:
            guard let frame = NSApp.keyWindow?.frame else { return }
            PadMouse.virtual = CGPoint(x: frame.minX + numbers[0], y: frame.maxY - numbers[1])
        case "tree":
            func dump(_ object: NSObject, _ depth: Int) {
                guard depth < 40 else { return }
                let any = object as AnyObject
                let role = (any.accessibilityRole?() ?? nil)?.rawValue ?? "-"
                let children = ((any.accessibilityChildren?() ?? nil) ?? []).compactMap { $0 as? NSObject }
                say("  \(depth) \(role) \(String(describing: type(of: object)).prefix(40)) kids=\(children.count) rows=\((any.accessibilityRows?() ?? nil)?.count ?? -1) label=\(((any.accessibilityLabel?() ?? nil) ?? "")) value=\(((any.accessibilityValue?() ?? nil).map { "\($0)" } ?? ""))")
                children.forEach { dump($0, depth + 1) }
            }
            if let view = NSApp.keyWindow?.contentView { dump(view, 0) }
        case "press":
            guard let mouse = PadMouse.virtual, let window = PadMouse.frontToBack.first(where: { $0.frame.contains(mouse) }) else { return }
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                if let event = NSEvent.mouseEvent(
                    with: type, location: window.convertPoint(fromScreen: mouse), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { window.sendEvent(event) }
                await wait(60)
            }
        case "cpu":
            func used() -> Double {
                var u = rusage(); getrusage(RUSAGE_SELF, &u)
                return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) * 1000
                    + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1000
            }
            let (start, before) = (CACurrentMediaTime(), used())
            let span = (numbers.first ?? 1000) / 1000
            var (last, gap) = (start, 0.0)
            while CACurrentMediaTime() - start < span {
                try? await Task.sleep(for: .milliseconds(4))
                let now = CACurrentMediaTime(); gap = max(gap, now - last); last = now
            }
            let wall = (CACurrentMediaTime() - start) * 1000
            say("cpu \(args.dropFirst().joined(separator: " ")): \(Int((used() - before) / wall * 100))% longest gap \(Int(gap * 1000)) ms")
        case "cost":
            let start = CACurrentMediaTime()
            for _ in 0..<50 { _ = PadStops.debugStops() }
            say("cost \((CACurrentMediaTime() - start) * 20) ms")
        case "stops": for stop in PadStops.debugStops() { say("  " + describe(stop)) }
        case "walk": await walk()
        case "key" where numbers.count == 1:
            guard let window = NSApp.keyWindow else { return say("no key window") }
            let code = UInt16(numbers[0])
            for type in [NSEvent.EventType.keyDown, .keyUp] {
                let text = code == 53 ? "\u{1b}" : code == 48 ? "\t" : code == 49 ? " " : code == 36 ? "\r" : ""
                NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                 windowNumber: window.windowNumber, context: nil, characters: text,
                                 charactersIgnoringModifiers: text, isARepeat: false, keyCode: code).map(NSApp.sendEvent)
            }
        case "focus":
            say("focus window=\(NSApp.keyWindow.map { String(describing: type(of: $0)) } ?? "-") sheet=\(NSApp.mainWindow?.attachedSheet != nil) responder=\(NSApp.keyWindow?.firstResponder.map { String(describing: type(of: $0)).prefix(50) } ?? "-")")
        case "tailnet": TailnetModel.shared.showDemo()
        case "settings":
            SettingsPanel.shared.toggle()
            keepPanels()
        case "details":
            let store = ShotMock.pageStore
            if let host = store.hosts.first(where: { $0.id == ShotMock.battlestationID }) {
                HostPanel.shared.toggle(host, store: store)
            }
            keepPanels()
        case "open": open(args.first ?? "", Array(args.dropFirst()))
        case "shot": shot(args.first ?? "shot")
        case "model":
            if ShotPadDemo.controller == nil { ShotPadDemo.controller = GCController.withExtendedGamepad() }
            if let layout = PadTestLayout(rawValue: args.joined(separator: " ")) { ShotPadDemo.show(layout) } else { say("? model") }
        case "tilt": ShotPadDemo.tilt(degrees: numbers.first ?? 45, pitch: numbers.count > 1 ? numbers[1] : 16)
        case "upscale":
            withAnimation(.smooth(duration: 0.35)) {
                UserDefaults.standard.set(args.first ?? "off", forKey: DefaultsKey.upscaleQuality)
            }
        case "testing":
            ShotPadDemo.testing = args.first == "on"
            NotificationCenter.default.post(name: ShotPadDemo.changed, object: nil)
        case "weapon":
            ShotPadDemo.choose(args.joined(separator: " "))
            NotificationCenter.default.post(name: ShotPadDemo.changed, object: nil)
        case "rumble":
            ShotPadDemo.rumble(args.joined(separator: " "))
            NotificationCenter.default.post(name: ShotPadDemo.changed, object: nil)
        case "buzz" where numbers.count == 2: ShotPadDemo.buzz(Float(numbers[0]), Float(numbers[1]))
        case "shoot": await ShotPadDemo.shoot(seconds: (numbers.first ?? 1500) / 1000)
        case "play": await ShotPadDemo.play(seconds: (numbers.first ?? 2000) / 1000)
        case "film", "cut", "real":
            guard #available(macOS 15, *), let window = NSApp.windows.first(where: { $0.canBecomeMain && $0.isVisible }) else { return }
            let front = verb == "real" ? opened.last ?? window : window
            let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["PAD_WALK_OUT"] ?? NSTemporaryDirectory())
            for attempt in 1...4 { do {
                switch verb {
                case "film":
                    ShotFilm.current = ShotFilm()
                    try await ShotFilm.current?.start(front, to: folder.appending(path: "\(args.first ?? "film").mp4"))
                case "cut": try await ShotFilm.current?.stop()
                default: try await ShotFilm.still(front, to: folder.appending(path: "\(args.first ?? "real").png"))
                }
                say("\(verb) ok")
                break
            } catch {
                say("\(verb) try \(attempt) \((error as NSError).code)")
                await wait(400)
            } }
        case "quit": exit(0)
        default: say("? \(verb)")
        }
    }

    private static func keepPanels() {
        for case let panel as NSPanel in NSApp.windows where panel.hidesOnDeactivate {
            panel.hidesOnDeactivate = false
            panel.orderFront(nil)
        }
    }

    private static func dpad(_ pad: GCExtendedGamepad, _ x: Float, _ y: Float) async {
        pad.dpad.setValueForXAxis(x, yAxis: y)
        await wait(50)
        pad.dpad.setValueForXAxis(0, yAxis: 0)
        await wait(60)
    }

    private static func describe(_ stop: (object: NSObject, rect: CGRect, name: String)) -> String {
        let window = NSApp.keyWindow?.frame ?? .zero
        let r = stop.rect
        return "\(stop.name) x\(Int(r.minX - window.minX)) y\(Int(window.maxY - r.maxY)) \(Int(r.width))x\(Int(r.height))"
    }

    private static func state() {
        let key = NSApp.keyWindow
        let chosen = PadStops.debugStops().first { $0.object === PadStops.debugSelected }
        say("key=\(key.map { "\(type(of: $0)) \($0.title) \(Int($0.frame.width))x\(Int($0.frame.height))" } ?? "none") "
            + "chosen=\(chosen.map(describe) ?? "none")")
        for window in PadMouse.frontToBack {
            say("  window \(type(of: window)) \(window.title) \(window.frame)")
        }
    }

    private static func walk() async {
        if PadStops.debugSelected == nil { PadStops.first() }
        guard let start = PadStops.debugSelected else { return say("walk: nothing to choose") }
        var seen: [ObjectIdentifier: (NSObject, String)] = [:]
        var queue = [start]
        while let view = queue.popLast() {
            guard seen[ObjectIdentifier(view)] == nil else { continue }
            PadStops.debugLand(on: view)
            await wait(15)
            let all = PadStops.debugStops()
            guard let stop = all.first(where: { $0.object === view }) else {
                say("  GONE \(type(of: view)) once chosen")
                continue
            }
            seen[ObjectIdentifier(view)] = (view, describe(stop))
            if let window = NSApp.keyWindow, !window.frame.insetBy(dx: -1, dy: -1).contains(stop.rect) {
                say("  OUTSIDE \(describe(stop))")
            }
            for direction in [PadStopMath.Direction.right, .left, .up, .down] {
                PadStops.debugLand(on: view)
                PadStops.debugMove(direction)
                if let next = PadStops.debugSelected, next !== view { queue.append(next) }
            }
        }
        let left = PadStops.debugStops().filter { seen[ObjectIdentifier($0.object)] == nil }
        say("walk: reached \(seen.count), unreached \(left.count)")
        for stop in left { say("  UNREACHED \(describe(stop))") }
    }

    private static func shot(_ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["PUNKTFUNK_SHOT_DIR"] else { return }
        for (index, window) in PadMouse.frontToBack.enumerated() {
            guard let view = window.contentView?.superview ?? window.contentView,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { continue }
            view.cacheDisplay(in: view.bounds, to: rep)
            if let context = NSGraphicsContext(bitmapImageRep: rep) {
                context.cgContext.setBlendMode(.destinationOver)
                context.cgContext.setFillColor(CGColor(gray: 0.12, alpha: 1))
                context.cgContext.fill(CGRect(x: 0, y: 0, width: rep.pixelsWide, height: rep.pixelsHigh))
                context.flushGraphics()
            }
            try? rep.representation(using: .png, properties: [:])?
                .write(to: URL(fileURLWithPath: "\(dir)/\(name)-\(index).png"))
        }
        say("shot \(name)")
    }
}
// End: ShotPadShell
#endif
