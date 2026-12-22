#if os(macOS)
import SwiftUI
import UserNotifications

private enum AlertKey {
    static let online = "streamNotifications.online"
    static let loss = "streamNotifications.loss"
    static let updates = "streamNotifications.updates"
    static let observed = "streamNotifications.observedMain"
    static let notified = "streamNotifications.notifiedMain"
}

private final class StreamNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }
}

@MainActor
enum StreamNotifications {
    private static let delegate = StreamNotificationDelegate()
    private static let defaults = UserDefaults.standard
    private static var updateTask: Task<Void, Never>?

    static func launch() {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return }
        UNUserNotificationCenter.current().delegate = delegate
        Task {
            guard defaults.bool(forKey: AlertKey.updates),
                  await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized
            else { return }
            scheduleUpdates()
        }
    }

    static func hostOnline(_ name: String, id: UUID) {
        post(AlertKey.online, id: id.uuidString, title: "Host online", body: "\(name) is reachable.")
    }

    static func connectionLost() {
        post(AlertKey.loss, id: "connectionLost", title: "Connection lost",
             body: "The connection to your streaming host was interrupted.")
    }

    private static func post(_ key: String, id: String, title: String, body: String) {
        guard Bundle.main.bundleURL.pathExtension == "app", defaults.bool(forKey: key) else { return }
        Task { try? await deliver(key, id: id, title: title, body: body) }
    }

    private static func deliver(_ key: String, id: String, title: String, body: String) async throws {
        guard defaults.bool(forKey: key) else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        try await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "stream.\(id)", content: content, trigger: nil))
    }

    fileprivate static func scheduleUpdates() {
        guard defaults.bool(forKey: AlertKey.updates) else {
            updateTask?.cancel()
            updateTask = nil
            return
        }
        guard updateTask == nil else { return }
        updateTask = Task {
            while !Task.isCancelled {
                if FluxBoost.active {
                    do { try await Task.sleep(for: .seconds(60)) } catch { return }
                    continue
                }
                await checkUpdate()
                do { try await Task.sleep(for: .seconds(86400)) } catch { return }
            }
        }
    }

    // Read the installed revision or the lightweight tag directly when
    // accessible. A sandboxed clone can instead track main from the first successful check.
    private static func localBase() -> String? {
        if let built = Bundle.main.object(forInfoDictionaryKey: "FluxArcBase") as? String,
           let sha = revision(built) { return sha }
        let tag = Bundle.main.bundleURL.deletingLastPathComponent()
            .appendingPathComponent("punktfunk/.git/refs/tags/clone-base")
        guard let raw = try? String(contentsOf: tag, encoding: .utf8) else { return nil }
        return revision(raw)
    }

    static func revision(_ raw: String) -> String? {
        let sha = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return sha.count == 40 && sha.allSatisfy(\.isHexDigit) ? sha.lowercased() : nil
    }

    private static func checkUpdate() async {
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .authorized,
              !Task.isCancelled, defaults.bool(forKey: AlertKey.updates) else { return }

        let url = URL(string: "https://api.github.com/repos/punktfunk/punktfunk/commits/main")!
        struct Commit: Decodable { let sha: String }
        let request = URLRequest(url: url, timeoutInterval: 20)
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        guard let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let commit = try? JSONDecoder().decode(Commit.self, from: data),
              let head = revision(commit.sha),
              !Task.isCancelled, defaults.bool(forKey: AlertKey.updates) else { return }

        let base = localBase()
        let previous = defaults.string(forKey: AlertKey.observed)
        if base == head || (base == nil && previous == nil) {
            defaults.set(head, forKey: AlertKey.observed)
            return
        }
        guard (base != nil || previous != head),
              defaults.string(forKey: AlertKey.notified) != head else { return }
        do {
            try await deliver(AlertKey.updates, id: "update", title: "Punktfunk update available",
                              body: "Open Settings → About to review the update.")
            defaults.set(head, forKey: AlertKey.notified)
            defaults.set(head, forKey: AlertKey.observed)
        } catch {
            // Retry on the next check.
        }
    }
}

struct StreamNotificationSection: View {
    @AppStorage(AlertKey.online) private var online = false
    @AppStorage(AlertKey.loss) private var loss = false
    @AppStorage(AlertKey.updates) private var updates = false
    @State private var denied = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Section("Notifications") {
            Toggle("Saved host comes online", isOn: $online)
            Toggle("Stream connection lost", isOn: $loss)
            Toggle("Punktfunk update available", isOn: $updates)
            Text("Update alerts check GitHub when enabled, at launch and daily while open. If the local clone tag is inaccessible, alerts track changes to main after the first check.")
                .font(.caption)
                .foregroundStyle(.secondary)
            if denied && (online || loss || updates) {
                Text("Allow notifications for FluxArc in System Settings → Notifications.")
                    .foregroundStyle(.secondary)
            }
        }
        .onChange(of: updates) { _, enabled in
            if !enabled { StreamNotifications.scheduleUpdates() }
        }
        .task(id: [online, loss, updates, phase == .active]) {
            guard Bundle.main.bundleURL.pathExtension == "app", phase == .active, online || loss || updates else { return }
            let center = UNUserNotificationCenter.current()
            let status = await center.notificationSettings().authorizationStatus
            var allowed = status == .authorized
            if status == .notDetermined {
                allowed = (try? await center.requestAuthorization(options: [.alert])) == true
            }
            guard !Task.isCancelled else { return }
            denied = !allowed
            if allowed && updates { StreamNotifications.scheduleUpdates() }
        }
    }
}
#endif
