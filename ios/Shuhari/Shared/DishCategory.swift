import SwiftUI

/// The course a dish belongs to — an aggregate-level identity set once at import
/// (shared across every version), and the axis the library sorts on. Distinct
/// from `RecipeType` (dish vs Thermomix): a Thermomix soup and a plated soup are
/// both `.soup`.
enum DishCategory: String, CaseIterable, Sendable, Codable, Identifiable {
    case starter
    case main
    case dessert
    case soup
    case sauce
    case baking
    case drink

    var id: String { rawValue }

    /// The course as a library tab names it — the recipes it holds ("Plats").
    var pluralLabel: String {
        switch self {
        case .starter: "Entrées"
        case .main: "Plats"
        case .dessert: "Desserts"
        case .soup: "Soupes"
        case .sauce: "Sauces"
        case .baking: "Boulangerie"
        case .drink: "Boissons"
        }
    }

    var label: String {
        switch self {
        case .starter: "Entrée"
        case .main: "Plat"
        case .dessert: "Dessert"
        case .soup: "Soupe"
        case .sauce: "Sauce"
        case .baking: "Boulangerie"
        case .drink: "Boisson"
        }
    }

    /// An SF Symbol standing in for the course — used on badges and the import
    /// category picker — outline forms throughout, matching the unfilled `RecipeType`
    /// icon every screen pairs these with. SF Symbols ships no bowl and no bread
    /// glyph, so soup borrows the steaming cup and baking the oven.
    var iconName: String {
        switch self {
        case .starter: "leaf"
        case .main: "fork.knife"
        case .dessert: "birthday.cake"
        case .soup: "cup.and.heat.waves"
        case .sauce: "drop"
        case .baking: "oven"
        case .drink: "wineglass"
        }
    }

    var iconImage: Image { Image(systemName: iconName) }
}
