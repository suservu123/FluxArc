import PunktfunkShared
import SwiftUI

// MARK: - Live language switch
// Rebuilds a view when the picker changes, so its texts are looked up again.
// Links: applied in ContentView.swift and PunktfunkClientApp.swift.
private struct FollowsLanguage: ViewModifier {
    static let key = "fluxarc.language"
    @AppStorage(FollowsLanguage.key) private var language = ""

    func body(content: Content) -> some View { content.id(language) }
}

extension View {
    func followsLanguage() -> some View { modifier(FollowsLanguage()) }
}
// End: Live language switch

#if os(macOS)

// MARK: - Language picker
// Picks the app's language, by writing the same per-app key System Settings writes.
// The list is whatever the build carries, so a new l10n file shows up by itself.
// Links: shown by Settings/SettingsView.swift; texts live in l10n/messages/apple.
struct LanguageSection: View {
    private static let key = "AppleLanguages"
    private static let codes = Bundle.main.localizations
        .filter { $0 != "Base" }
        .sorted { name($0).localizedCompare(name($1)) == .orderedAscending }

    @State private var choice = LanguageSection.saved

    // Only the app's own domain: the global list would read as a choice nobody made.
    private static var saved: String {
        let own = Bundle.main.bundleIdentifier.flatMap {
            UserDefaults.standard.persistentDomain(forName: $0)
        }
        return (own?[key] as? [String])?.first ?? ""
    }

    // Each language is named in itself, so it can be found from any other one.
    private static func name(_ code: String) -> String {
        let locale = Locale(identifier: code)
        return locale.localizedString(forIdentifier: code)?.capitalized(with: locale) ?? code
    }

    var body: some View {
        Section {
            Picker(L10n.appleLanguage, selection: $choice) {
                Text(L10n.appleLanguageSystem).tag("")
                ForEach(Self.codes, id: \.self) { Text(Self.name($0)).tag($0) }
            }
            .onChange(of: choice) { _, code in
                if code.isEmpty {
                    UserDefaults.standard.removeObject(forKey: Self.key)
                } else {
                    UserDefaults.standard.set([code], forKey: Self.key)
                }
                // After the language itself, so the rebuilt views read the new one.
                UserDefaults.standard.set(code, forKey: FollowsLanguage.key)
            }
        }
    }
}
// End: Language picker
#endif
