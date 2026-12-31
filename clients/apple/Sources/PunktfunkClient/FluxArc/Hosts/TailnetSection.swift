#if os(macOS)
import PunktfunkKit
import SwiftUI

// MARK: - TailnetPanel
// Tailscale panel, Settings page and toolbar button. Links: DesignSystem.swift, TailnetModel.swift,
// TailnetNode.swift.
struct TailnetPanel: View {
    var model: TailnetModel = .shared
    var onPick: ((TailnetNode.Peer) -> Void)?
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Works only inside this app. It does not change your Mac's network or VPN.")
                .settingNote()
            if !model.enabled {
                Button("Connect to your tailnet", systemImage: "network") { model.connect() }
            } else if let status = model.status {
                content(status)
            } else {
                HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Starting…") }
            }
            if let failure = model.failure { Text(failure).settingNote().foregroundStyle(.red) }
            HStack {
                webMenu
                Spacer()
                if model.status?.isRunning == true {
                    Button("Disconnect", role: .destructive) { model.disconnect() }
                }
            }
        }
    }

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
            Text("Signed in means FluxArc has joined your tailnet. Each PC below can still be off.")
                .settingNote()
            ForEach(s.peers) { peer in row(peer) }
        } else {
            HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Connecting… (\(s.state))") }
        }
    }

    @ViewBuilder private func row(_ peer: TailnetNode.Peer) -> some View {
        let label = HStack {
            Circle().fill(peer.online ? Color.green : Color.gray).frame(width: 8, height: 8).accessibilityHidden(true)
            Text(peer.name)
            if !peer.online { Text("Offline").font(.caption).foregroundStyle(.secondary) }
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
            label.accessibilityElement(children: .combine)
        }
    }
}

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
        .accessibilityLabel(Text(badge.help))
        .help(Text(badge.help))
        .popover(isPresented: $shown, arrowEdge: .bottom) {
            TailnetPanel().padding(16).frame(width: 320)
        }
    }
}
// End: TailnetPanel
#endif
