import Foundation

/// A library row: how many versions the recipe has and its best attempt rating
/// ("the highest star" across every version it ever cooked). `Codable` because a
/// tab's opening page is kept on disk from one launch to the next — `LibraryCache`.
struct LibraryRecipe: Identifiable, Sendable, Codable {
    let id: String
    let title: String
    let category: DishCategory
    /// How it is brewed — nil on anything that is not a coffee.
    var method: BrewMethod? = nil
    /// What the cook files it under — the row shows the ones that wear an icon.
    var tags: [Tag] = []
    let favorite: Bool
    let versionCount: Int
    /// How many of those versions are waiting to be cooked — `0` when none is.
    let toTestCount: Int
    let bestRating: Int?
    let updatedAt: Date
    /// The picture the row shows (see `Cover`), nil when the recipe has none.
    var cover: Cover? = nil
}

/// One line of the notebook's index — a library row, read off the recipe document
/// alone (every count and the cover are denormalized there, no version is read). The
/// whole library fits in one light read, which is what lets a title search and the
/// Favoris / À tester lenses reach recipes the paginated list has not loaded yet.
struct LibraryIndexEntry: Identifiable, Sendable {
    let id: String
    let title: String
    let category: DishCategory
    /// How it is brewed — nil on anything that is not a coffee.
    var method: BrewMethod? = nil
    var tags: [Tag] = []
    let favorite: Bool
    var versionCount = 1
    var toTestCount = 0
    var bestRating: Int? = nil
    var updatedAt = Date.distantPast
    /// The row's thumbnail — nil draws the placeholder.
    var cover: Cover? = nil

    /// The entry drawn as a library row.
    var row: LibraryRecipe {
        LibraryRecipe(
            id: id,
            title: title,
            category: category,
            method: method,
            tags: tags,
            favorite: favorite,
            versionCount: versionCount,
            toTestCount: toTestCount,
            bestRating: bestRating,
            updatedAt: updatedAt,
            cover: cover
        )
    }

    /// The entries whose title holds what was typed, whatever the case and the
    /// accents ("creme" finds "Crème brûlée"). Titles that START with it come first —
    /// that is how a name is remembered — then the favourites, then the alphabet.
    static func matching(_ typed: String, in index: [LibraryIndexEntry]) -> [LibraryIndexEntry] {
        let needle = folded(typed.trimmingCharacters(in: .whitespaces))
        guard !needle.isEmpty else { return [] }
        return index
            .compactMap { entry -> (entry: LibraryIndexEntry, title: String)? in
                let title = folded(entry.title)
                return title.contains(needle) ? (entry, title) : nil
            }
            .sorted { lhs, rhs in
                let (lhsStarts, rhsStarts) = (lhs.title.hasPrefix(needle), rhs.title.hasPrefix(needle))
                if lhsStarts != rhsStarts { return lhsStarts }
                if lhs.entry.favorite != rhs.entry.favorite { return lhs.entry.favorite }
                return lhs.title < rhs.title
            }
            .map(\.entry)
    }

    private static func folded(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
    }
}

extension LibraryIndexEntry {
    /// A row read back as an index entry — previews and the debug gallery.
    init(row: LibraryRecipe) {
        self.init(
            id: row.id,
            title: row.title,
            category: row.category,
            method: row.method,
            tags: row.tags,
            favorite: row.favorite,
            versionCount: row.versionCount,
            toTestCount: row.toTestCount,
            bestRating: row.bestRating,
            updatedAt: row.updatedAt,
            cover: row.cover
        )
    }
}

/// How the library cuts its rows into sections — one axis per sort: the month of
/// the last update, the dish course, or the brew method in the coffee tab.
enum LibraryGrouping: Sendable {
    case month
    case course
    case method
}

/// One course's worth of library recipes — the library is grouped by dish course
/// ("Entrée", "Plat", …) when sorted by "Type de plat".
struct LibraryCourseGroup: Identifiable, Sendable {
    let id: String
    let label: String
    let recipes: [LibraryRecipe]

    /// Cut accumulated (already server-sorted) recipes into course sections. The
    /// section order is the course order itself — `DishCategory.allCases` mirrors the
    /// server's `categoryRank` — and within a course the server's order (favourites
    /// first, then by best rating) is kept as is. Empty courses have no section.
    static func grouping(_ recipes: [LibraryRecipe]) -> [LibraryCourseGroup] {
        DishCategory.allCases.compactMap { course in
            let rows = recipes.filter { $0.category == course }
            guard !rows.isEmpty else { return nil }
            return LibraryCourseGroup(id: course.rawValue, label: course.label, recipes: rows)
        }
    }
}

/// One brew method's worth of coffees — the coffee tab is grouped by method
/// ("Espresso", "V60", …) when sorted by "Méthode".
struct LibraryMethodGroup: Identifiable, Sendable {
    let id: String
    let label: String
    let recipes: [LibraryRecipe]

    /// Cut accumulated (already server-sorted) coffees into method sections. The
    /// section order is the brewing order itself — `BrewMethod.allCases` mirrors
    /// the server's `methodRank` — and within a method the server's order
    /// (favourites first, then by best rating) is kept as is. Empty methods have no section.
    static func grouping(_ recipes: [LibraryRecipe]) -> [LibraryMethodGroup] {
        BrewMethod.allCases.compactMap { method in
            let rows = recipes.filter { $0.method == method }
            guard !rows.isEmpty else { return nil }
            return LibraryMethodGroup(id: method.rawValue, label: method.label, recipes: rows)
        }
    }
}

/// One month's worth of library recipes — the library is grouped by the month of
/// each recipe's last update (e.g. "Juillet 2026") instead of by type.
struct LibraryMonthGroup: Identifiable, Sendable {
    /// A sortable `yyyy-MM` key that also identifies the section.
    let id: String
    let label: String
    let recipes: [LibraryRecipe]

    /// Group accumulated (already server-sorted) recipes by the month of their last
    /// update — most recent month first, and within a month the most recently updated
    /// first. Used by the paginated library when sorted by "Dernière modification".
    static func grouping(_ recipes: [LibraryRecipe]) -> [LibraryMonthGroup] {
        let calendar = Calendar.current
        let buckets = Dictionary(grouping: recipes) { recipe in
            calendar.dateComponents([.year, .month], from: recipe.updatedAt)
        }
        return buckets
            .map { components, recipes in
                LibraryMonthGroup(
                    id: MonthLabel.id(components),
                    label: MonthLabel.of(components, calendar: calendar),
                    recipes: recipes.sorted { $0.updatedAt > $1.updatedAt }
                )
            }
            .sorted { $0.id > $1.id }
    }
}

/// Whole-index filters shared by the library tabs, plus the coffee method groups.
enum LibraryLens: String, Sendable, CaseIterable {
    case all
    case favorites
    case toTest = "to-test"
    case espressoGroup = "espresso-group"
    case filterGroup = "filter-group"
    case milkGroup = "milk-group"

    func includes(_ row: LibraryRecipe) -> Bool {
        switch self {
        case .all: true
        case .favorites: row.favorite
        case .toTest: row.toTestCount > 0
        case .espressoGroup: row.method == .espresso || row.method == .americano
        case .filterGroup: row.method == .v60 || row.method == .chemex || row.method == .drip
        case .milkGroup: row.method == .flatWhite || row.method == .latte || row.method == .cappuccino
        }
    }

    var label: String {
        switch self {
        case .all: "Tout"
        case .favorites: "Favoris"
        case .toTest: "À tester"
        case .espressoGroup: "Espresso"
        case .filterGroup: "Filtre"
        case .milkGroup: "Lait"
        }
    }

    /// Index rows in the order the tab is sorted on — the server's order, rebuilt on
    /// the device: the latest change first, or by course / method with the favourites
    /// and the best rated leading each.
    static func ordered(_ rows: [LibraryRecipe], by sort: RecipeSortOption) -> [LibraryRecipe] {
        switch sort {
        case .lastModified:
            return rows.sorted { $0.updatedAt > $1.updatedAt }
        case .dishCategory, .brewMethod:
            func rank(_ row: LibraryRecipe) -> Int {
                sort == .brewMethod
                    ? (row.method.flatMap { BrewMethod.allCases.firstIndex(of: $0) } ?? .max)
                    : (DishCategory.allCases.firstIndex(of: row.category) ?? .max)
            }
            return rows.sorted { lhs, rhs in
                if rank(lhs) != rank(rhs) { return rank(lhs) < rank(rhs) }
                if lhs.favorite != rhs.favorite { return lhs.favorite }
                if (lhs.bestRating ?? 0) != (rhs.bestRating ?? 0) {
                    return (lhs.bestRating ?? 0) > (rhs.bestRating ?? 0)
                }
                return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
            }
        }
    }
}
