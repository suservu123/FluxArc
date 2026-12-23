// The host cards' OS marks: template vector imagesets in Resources/OsIcons.xcassets
// (generated from the repo's assets/os-icons masters by scripts/gen-os-icons.sh —
// per-mark provenance and licensing in that directory's README), resolved from the host's
// OS-identity chain via PunktfunkShared's `osIconTokens` walk. Template rendering means
// they tint with `foregroundStyle` like an SF Symbol.

import PunktfunkShared
import SwiftUI

/// The icon tokens this client ships art for, each with the name the mark is read out as: the
/// families a chain can land on, plus the distro leaves that earn their own mark because "a
/// Bazzite box" and "a Fedora box" are different machines to the person reading the card. A
/// distro with no mark of its own still degrades to its family's and finally to Tux via the
/// chain walk.
private let osIconNames: [String: String] = [
    "windows": "Windows", "apple": "macOS", "linux": "Linux", "steam": "SteamOS",
    "ubuntu": "Ubuntu", "fedora": "Fedora", "arch": "Arch", "debian": "Debian",
    "nixos": "NixOS", "opensuse": "openSUSE", "bazzite": "Bazzite", "cachyos": "CachyOS",
    "nobara": "Nobara", "omarchy": "Omarchy",
]

/// The mark for an OS-identity chain (`linux/fedora/bazzite`, ...), or nil — no view at
/// all — when the host doesn't advertise one or nothing in the chain is recognized.
public func osIconImage(for chain: String?) -> Image? {
    osIconTokens(chain)
        .first { osIconNames[$0] != nil }
        .map { Image("os-\($0)", bundle: .module) }
}

/// The name of the OS that mark stands for: its accessibility label, which a control that
/// combines its children takes only from an explicit modifier.
public func osIconName(for chain: String?) -> String? {
    osIconTokens(chain).lazy.compactMap { osIconNames[$0] }.first
}

/// Each mark's own colour, for the glow of its tile.
private let osIconColors: [String: UInt32] = [
    "windows": 0x00ADEF, "apple": 0x9AA0AA, "linux": 0xD99414, "steam": 0x1A5C96,
    "ubuntu": 0xE95420, "fedora": 0x3C6EB4, "arch": 0x1793D1, "debian": 0xA80030,
    "nixos": 0x5277C3, "opensuse": 0x73BA25, "bazzite": 0x8A2BE2, "cachyos": 0x00AA88,
    "nobara": 0x9AA0AA, "omarchy": 0x3F9B6F,
]

/// The full-colour mark `osIconImage` picks and its colour, or nil where it picks none.
public func osIconColorMark(for chain: String?) -> (image: Image, tint: Color)? {
    guard let token = osIconTokens(chain).first(where: { osIconNames[$0] != nil }),
        let rgb = osIconColors[token]
    else { return nil }
    let tint = Color(
        red: Double(rgb >> 16 & 0xFF) / 255, green: Double(rgb >> 8 & 0xFF) / 255,
        blue: Double(rgb & 0xFF) / 255)
    return (Image("os-color-\(token)", bundle: .module), tint)
}
