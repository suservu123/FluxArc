// TailnetSection.swift — the Tailnet UI (macOS): a toolbar button with a sign-in badge, the
// panel it opens, and the same panel as a section of Add host. All of it reads TailnetModel.
#if os(macOS)
import PunktfunkKit
import SwiftUI

/// What the node is doing, and the devices on the tailnet. With `onPick`, a device is a button.
struct TailnetPanel: View {
    var model: TailnetModel = .shared
    var onPick: ((TailnetNode.Peer) -> Void)?
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Works only inside this app. It does not change your Mac's network or VPN.")
                .font(.caption).foregroundStyle(.secondary)
            if !model.enabled {
                Button("Connect to your tailnet", systemImage: "network") { model.connect() }
            } else if let status = model.status {
                content(status)
            } else {
                HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Starting…") }
            }
            if let failure = model.failure { Text(failure).font(.caption).foregroundStyle(.red) }
            webMenu
        }
    }

    /// Tailscale's own pages, in the browser: they need your Tailscale account, not this app.
    private var webMenu: some View {
        Menu("Open Tailscale on the web", systemImage: "safari") {
            ForEach(Self.webPages, id: \.path) { page in
                Button(page.title) { openURL(URL(string: "https://login.tailscale.com/admin/\(page.path)")!) }
            }
        }
        .menuStyle(.button)
    }

    private static let webPages: [(title: LocalizedStringKey, path: String)] = [
        ("Devices", "machines"),
        ("Access controls", "acls"),
        ("DNS", "dns"),
        ("Auth keys", "settings/keys"),
    ]

    @ViewBuilder private func content(_ s: TailnetNode.Status) -> some View {
        if let url = s.authURL, !s.isRunning {
            Button("Sign in to Tailscale", systemImage: "person.crop.circle.badge.checkmark") { openURL(url) }
            Text("Waiting for you to finish signing in in the browser.")
                .font(.caption).foregroundStyle(.secondary)
        } else if s.isRunning {
            if let me = s.selfName {
                Label("Signed in as \(me) · \(s.selfIPs.first ?? "")", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green).font(.caption)
            }
            if s.peers.isEmpty {
                Text("No other devices on this tailnet yet.").foregroundStyle(.secondary)
            }
            ForEach(s.peers) { peer in row(peer) }
            Button("Disconnect", role: .destructive) { model.disconnect() }
        } else {
            HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Connecting… (\(s.state))") }
        }
    }

    @ViewBuilder private func row(_ peer: TailnetNode.Peer) -> some View {
        let label = HStack {
            Circle().fill(peer.online ? Color.green : Color.gray).frame(width: 8, height: 8)
            Text(peer.name)
            if peer.online, peer.path != .idle {
                Text(peer.path == .direct ? "Direct" : "Relay")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(peer.path == .direct ? Color.green : Color.orange)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(Capsule().fill((peer.path == .direct ? Color.green : Color.orange).opacity(0.15)))
            }
            Spacer()
            Text(peer.os).font(.caption).foregroundStyle(.secondary)
        }
        if let onPick {
            Button { onPick(peer) } label: { label }.buttonStyle(.plain).disabled(!peer.online)
        } else {
            label.opacity(peer.online ? 1 : 0.5)
        }
    }
}

/// The "Tailnet" block at the top of Add host: picking a device fills in name and address.
/// Add host: one menu row of the tailnet's online devices, only when signed in. The sign-in,
/// the full list and Disconnect live in the toolbar button and Settings → Tailscale.
struct TailnetSection: View {
    @Binding var name: String
    @Binding var address: String
    var model: TailnetModel = .shared

    var body: some View {
        let online = (model.status?.peers ?? []).filter(\.online)
        if model.badge == .signedIn, !online.isEmpty {
            Menu {
                ForEach(online) { peer in
                    Button(peer.name) { name = peer.name; address = peer.address }
                }
            } label: {
                Label("Pick a Tailscale device", systemImage: "network")
            }
        }
    }
}

/// A toolbar button for the app's tailnet node. A small badge says whether it is signed in:
/// a green tick, an orange dots while it works, a grey cross when it is not.
/// The Settings tab: the same panel, on a glass card under a header icon that carries the
/// signed-in badge, so the account state reads at a glance.
struct TailnetSettingsPage: View {
    var model: TailnetModel = .shared

    private var badge: (symbol: String, color: Color, text: LocalizedStringKey) {
        switch model.badge {
        case .signedIn: ("checkmark.circle.fill", .green, "Signed in")
        case .working: ("ellipsis.circle.fill", .orange, "Connecting…")
        case .signedOut: ("xmark.circle.fill", .secondary, "Not signed in")
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 10) {
                    DS.HeroIcon(systemName: "network")
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: badge.symbol)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(badge.color)
                                .background(Circle().fill(DS.background).padding(-2))
                                .offset(x: 2, y: 2)
                        }
                    Text("Tailscale").font(.title2.weight(.semibold))
                    Text(badge.text).font(.subheadline).foregroundStyle(.secondary)
                }
                .animation(DS.pop, value: model.badge)
                TailnetPanel()
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .dsCard()
            }
            .padding(20)
        }
    }
}

struct TailnetToolbarButton: View {
    var model: TailnetModel = .shared
    @State private var shown = false

    private var badge: (symbol: String, color: Color, help: LocalizedStringKey) {
        switch model.badge {
        case .signedIn: ("checkmark.circle.fill", .green, "Tailscale: signed in")
        case .working: ("ellipsis.circle.fill", .orange, "Tailscale: connecting")
        case .signedOut: ("xmark.circle.fill", .secondary, "Tailscale: not signed in")
        }
    }

    var body: some View {
        Button { shown.toggle() } label: {
            Image(systemName: "network")
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: badge.symbol)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(badge.color)
                        .background(Circle().fill(DS.background).padding(-1))
                        .offset(x: 5, y: 4)
                }
                .animation(DS.pop, value: model.badge)
        }
        .help(Text(badge.help))
        .popover(isPresented: $shown, arrowEdge: .bottom) {
            TailnetPanel().padding(16).frame(width: 320)
        }
    }
}
#endif
