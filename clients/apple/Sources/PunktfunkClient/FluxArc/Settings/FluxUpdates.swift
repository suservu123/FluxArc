#if os(macOS)
import PunktfunkShared
import SwiftUI
#if canImport(Sparkle)
import Sparkle
#endif
import AppKit

// MARK: - SparkleUpdates
// Updates of the GitHub download.
@MainActor
enum SparkleUpdates {
    #if canImport(Sparkle)
    private static let controller: SPUStandardUpdaterController? =
        Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") == nil ? nil
        : SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    static var check: (() -> Void)? { controller.map { c in { c.checkForUpdates(nil) } } }
    #else
    static let check: (() -> Void)? = nil
    #endif
}
// End: SparkleUpdates

// MARK: - FluxUpdates
// Updates of a local build: checks, builds and installs with updater/flux_update.py. Links:
// SessionModel.swift.
@MainActor
@Observable
final class FluxUpdates {
    static let shared = FluxUpdates()
    static let autoKey = "fluxarc.updates.auto"
    nonisolated static func revision(_ raw: String) -> String? {
        let sha = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return sha.count == 40 && sha.allSatisfy(\.isHexDigit) ? sha.lowercased() : nil
    }
    private let defaults = UserDefaults.standard
    private let helper = Bundle.main.bundleURL.deletingLastPathComponent()
        .appendingPathComponent("FluxArc Updater.app", isDirectory: true)
    let installed = Bundle.main.object(forInfoDictionaryKey: "FluxArcBase") as? String ?? ""
    struct Status: Codable {
        let id, step, message, latest: String
        let changes: [String]
        let stamp: Double
        let rollback: Bool
    }
    private(set) var status: Status?
    private(set) var busy = false
    private(set) var notice: String?
    private(set) var history: [Status] = []
    private var job: String?
    private var timer: Task<Void, Never>?
    private var schedule: Task<Void, Never>?
    private var waiting = false
    private var launched = false
    private var received: Status?

    var isCurrent: Bool {
        guard !busy, notice == nil, let status,
              ["current", "done"].contains(status.step),
              let local = FluxUpdates.revision(installed) else { return false }
        return FluxUpdates.revision(status.latest) == local
    }

    func checkOnOpen() {
        guard !busy, !SessionModel.anyStreaming, Bundle.main.bundleIdentifier == "io.unom.punktfunk.clone" else { return }
        request("check")
    }

    var progress: Double {
        switch status?.step {
        case "merge": 0.15
        case "core": 0.3
        case "swift": 0.65
        case "verify": 0.85
        case "ready", "install": 0.95
        default: 0.05
        }
    }
    private func listen() {
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("io.unom.punktfunk.clone.updater.status"), object: nil, queue: .main
        ) { [weak self] note in
            guard let text = note.object as? String,
                  let value = try? JSONDecoder().decode(Status.self, from: Data(text.utf8)) else { return }
            MainActor.assumeIsolated { self?.receive(value) }
        }
    }
    private func receive(_ value: Status) {
        guard value.id == defaults.string(forKey: "fluxarc.lastJob") else { return }
        received = value
        guard !busy else { return }
        status = value
        if ["done", "error", "current", "available"].contains(value.step) {
            finish(value)
        } else if Date().timeIntervalSince1970 - value.stamp < 10800 {
            poll(value.id)
        }
    }
    private func send(_ action: String, id: String) {
        var url = URLComponents()
        url.scheme = "fluxarc-updater"
        url.host = "run"
        url.queryItems = [
            URLQueryItem(name: "action", value: action), URLQueryItem(name: "id", value: id),
            URLQueryItem(name: "token", value: Bundle.main.object(forInfoDictionaryKey: "FluxArcToken") as? String),
        ]
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        config.createsNewApplicationInstance = true
        NSWorkspace.shared.open([url.url!], withApplicationAt: helper, configuration: config) { _, error in
            if let message = error?.localizedDescription {
                Task { @MainActor in
                    if self.job == id { self.fail(message) }
                }
            }
        }
    }
    func launch() {
        guard !launched, Bundle.main.bundleIdentifier == "io.unom.punktfunk.clone" else { return }
        launched = true
        if let data = defaults.data(forKey: "fluxarc.update.history") {
            history = (try? JSONDecoder().decode([Status].self, from: data)) ?? []
        }
        listen()
        if let last = defaults.string(forKey: "fluxarc.lastJob"), !history.contains(where: { $0.id == last }) {
            send("status", id: last)
        }
        scheduleAuto()
    }
    func scheduleAuto() {
        schedule?.cancel()
        guard defaults.bool(forKey: Self.autoKey) else { return }
        schedule = Task {
            while !Task.isCancelled {
                let elapsed = Date().timeIntervalSince1970 - defaults.double(forKey: "fluxarc.lastAuto")
                if !busy && !SessionModel.anyStreaming && (elapsed >= 86400 || elapsed < 0) {
                    defaults.set(Date().timeIntervalSince1970, forKey: "fluxarc.lastAuto")
                    request("update")
                }
                do { try await Task.sleep(for: .seconds(60)) } catch { return }
            }
        }
    }
    func request(_ action: String) {
        guard !busy else { return }
        if action == "update" && isCurrent && Date().timeIntervalSince1970 - (status?.stamp ?? 0) < 60 { return }
        if action != "check" && SessionModel.anyStreaming {
            notice = String(localized: L10n.appleFluxFinishStream)
            return
        }
        if action == "rollback" {
            defaults.set(false, forKey: Self.autoKey)
            schedule?.cancel()
        }
        let id = UUID().uuidString
        defaults.set(id, forKey: "fluxarc.lastJob")
        notice = String(localized: L10n.appleFluxStartingUpdater)
        status = nil
        received = nil
        poll(id)
        send(action, id: id)
    }
    private func fail(_ message: String) {
        timer?.cancel()
        notice = message
        busy = false
        job = nil
    }
    private func finish(_ value: Status) {
        busy = false
        notice = nil
        job = nil
        if ["done","error"].contains(value.step), !history.contains(where: { $0.id == value.id }) {
            history = Array(([value] + history).prefix(8))
            defaults.set(try? JSONEncoder().encode(history), forKey: "fluxarc.update.history")
        }
    }
    private func poll(_ id: String) {
        timer?.cancel()
        job = id
        busy = true
        waiting = false
        timer = Task {
            let start = Date()
            while !Task.isCancelled && job == id {
                if let s = received, s.id == id {
                    status = s
                    notice = nil
                    if ["done","error","current","available"].contains(s.step) { finish(s); return }
                    if s.step == "ready" {
                        if SessionModel.anyStreaming { notice = String(localized: L10n.appleFluxUpdateReady) }
                        else if !waiting {
                            waiting = true
                            NSApp.terminate(nil)
                        }
                    }
                    if Date().timeIntervalSince1970 - s.stamp > 10800 {
                        fail("Updater timed out. See STREAMAC/update.log."); return
                    }
                } else if Date().timeIntervalSince(start) > 30 {
                    fail("Updater did not respond. Check FluxArc Updater.app and update.log."); return
                }
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
        }
    }
}
// End: FluxUpdates

// MARK: - FluxUpdateSection
// Updates section in Settings.
struct FluxUpdateSection: View {
    @AppStorage(FluxUpdates.autoKey) private var auto = false
    @State private var model = FluxUpdates.shared
    @State private var confirm: String?
    @State private var showsHistory = false
    var body: some View {
        if let check = SparkleUpdates.check {
            Section(String(localized: L10n.appleFluxFluxUpdates)) {
                VStack(alignment: .leading, spacing: 6) {
                    Button(String(localized: L10n.appleFluxCheckUpdatesDots), action: check)
                    Text(String(localized: L10n.appleFluxChecksReleases)).settingNote()
                }
            }
        } else {
            localUpdates
        }
    }

    @ViewBuilder private var localUpdates: some View {
        Section(String(localized: L10n.appleFluxUpstreamUpdates)) {
            Text(String(localized: L10n.appleFluxBuiltHere))
                .settingNote()
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                        .font(.title2).foregroundStyle(.mint)
                    Text("Punktfunk · main").font(.headline)
                    Spacer()
                    Text(String(model.installed.prefix(9))).font(.system(.caption, design: .monospaced))
                }
                if model.busy { ProgressView(value: model.progress) }
                if model.isCurrent {
                    Label("No new Punktfunk changes", systemImage: "checkmark.circle.fill")
                        .font(.callout).foregroundStyle(.green)
                } else {
                    Text(model.notice ?? model.status?.message ?? String(localized: L10n.appleFluxCheckNew))
                        .font(.callout).foregroundStyle(model.status?.step == "error" && !model.busy ? Color.orange : .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Button(String(localized: L10n.appleFluxCheckUpdates)) { model.request("check") }
                    Button(String(localized: L10n.appleFluxUpdateNow)) { confirm = "update" }
                        .buttonStyle(.borderedProminent)
                        .tint(model.isCurrent ? Color.gray : Color.accentColor)
                        .disabled(model.isCurrent)
                        .help(model.isCurrent ? String(localized: L10n.appleFluxNoUpstream) : String(localized: L10n.appleFluxBuildLatest))
                    Spacer()
                    Button(String(localized: L10n.appleFluxRollback)) { confirm = "rollback" }.disabled(model.status?.rollback == false)
                }.disabled(model.busy)
            }.padding(.vertical, 5)
            .onAppear { model.checkOnOpen() }
            Toggle(String(localized: L10n.appleFluxAutoUpdate), isOn: $auto).disabled(model.busy)
                .onChange(of: auto) { _, _ in model.scheduleAuto() }
            Text(String(localized: L10n.appleFluxAutoUpdateNote))
                .settingNote()
            DisclosureGroup(isExpanded: $showsHistory) {
                if model.history.isEmpty { Text(String(localized: L10n.appleFluxNoHistory)).foregroundStyle(.secondary) }
                ForEach(model.history, id: \.id) { item in
                    VStack(alignment: .leading) {
                        Text(item.message)
                        Text(Date(timeIntervalSince1970: item.stamp).formatted()).font(.caption).foregroundStyle(.secondary)
                        if let subject = item.changes.first { Text(subject).font(.caption).lineLimit(2) }
                    }
                }
                if FluxUpdates.revision(model.installed) != nil,
                   let url = URL(string: "https://github.com/punktfunk/punktfunk/compare/" + model.installed + "...main") {
                    Link(String(localized: L10n.appleFluxViewUpstream), destination: url)
                }
            } label: {
                Text(String(localized: L10n.appleFluxUpdateHistory)).foldLabel($showsHistory)
            }
        }
        .alert(confirm == "rollback" ? String(localized: L10n.appleFluxRestoreAsk) : "Build and install from GitHub?",
               isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } }),
               presenting: confirm) { action in
            Button("Cancel", role: .cancel) {}
            Button(action == "rollback" ? "Restore" : "Update") { model.request(action) }
        } message: { action in
            Text(action == "rollback"
                ? "FluxArc will restart. Auto Update will turn off. Your saved settings stay in place."
                : "The local updater downloads and builds upstream main with your FluxArc changes. This may take several minutes. FluxArc restarts when no stream is active.")
        }
    }
}
// End: FluxUpdateSection
#endif
