import SwiftUI

/// Light, dark or whatever the phone says — chosen in Réglages, stored in the
/// `appearance` user default. A launch argument writes the same default for the
/// session (`-appearance dark`, `-appearance light`, `-appearance system`), which is
/// how a capture of either theme is taken without touching the settings.
enum AppAppearance: String, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    static let storageKey = "appearance"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: "Automatique"
        case .light: "Clair"
        case .dark: "Sombre"
        }
    }

    var systemImage: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Applies the chosen appearance to a whole window — the app root and the debug
/// gallery both wear it, so a gallery capture reads exactly like the app.
struct CarnetAppearance: ViewModifier {
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system.rawValue

    func body(content: Content) -> some View {
        content
            .preferredColorScheme(AppAppearance(rawValue: appearance)?.colorScheme)
            .tint(Carnet.accent)
    }
}

extension View {
    func carnetAppearance() -> some View { modifier(CarnetAppearance()) }
}
