import SwiftUI

/// The library's body: its first two recipes as large tiles side by side, then the
/// rest as compact rows. Under the "Dernière modification" sort the rows are cut by
/// month ("Juillet 2026"); filed by course or brew method, the order says it and the
/// facet tabs above name it. Each row navigates into the recipe sheet and prefetches
/// the next page as it appears; a `LoadMoreRow` sentinel closes the run while more
/// pages remain. Serves both the cooking notebook and the coffee tab.
struct LibrarySection: View {
    let recipes: [LibraryRecipe]
    /// `.month` cuts the rows by month; `.course` and `.method` keep one run.
    let grouping: LibraryGrouping
    var hasMore: Bool = false
    var loadMoreFailed: Bool = false
    /// Whether the two first recipes open as tiles — a search draws rows only.
    var leadsWithTiles = true
    var onPrefetch: (String) -> Void = { _ in }
    var onLoadMore: () async -> Void = {}

    private var lead: ArraySlice<LibraryRecipe> {
        guard leadsWithTiles else { return [] }
        let pair = recipes.prefix(2)
        // Do not put last month's second tile under this month's heading.
        if case .month = grouping, pair.count == 2,
           !Calendar.current.isDate(pair[0].updatedAt, equalTo: pair[1].updatedAt, toGranularity: .month) {
            return pair.prefix(1)
        }
        return pair
    }
    private var rest: [LibraryRecipe] { Array(recipes.dropFirst(lead.count)) }

    var body: some View {
        let firstMonth = grouping == .month ? LibraryMonthGroup.grouping(Array(lead)).first : nil
        LazyVStack(alignment: .leading, spacing: 0) {
            if let first = firstMonth {
                SectionTitle(first.label).padding(.bottom, 12)
            }
            if !lead.isEmpty {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(lead) { recipe in
                        link(recipe) {
                            LibraryTile(
                                title: recipe.title,
                                category: recipe.category,
                                method: recipe.method,
                                tags: recipe.tags.map(\.badge),
                                versionCount: recipe.versionCount,
                                toTestCount: recipe.toTestCount,
                                bestRating: recipe.bestRating,
                                favorite: recipe.favorite,
                                cover: recipe.cover,
                                height: lead.count == 1 ? 232 : 186
                            )
                        }
                    }
                }
                .padding(.bottom, 12)
            }

            switch grouping {
            case .month:
                ForEach(LibraryMonthGroup.grouping(rest)) { group in
                    if group.id != firstMonth?.id {
                        SectionTitle(group.label).padding(.top, 16).padding(.bottom, 4)
                    }
                    rows(group.recipes)
                }
            case .course, .method:
                rows(rest)
            }

            if hasMore {
                LoadMoreRow(
                    failed: loadMoreFailed,
                    loadingLabel: "Suite du carnet…",
                    onLoadMore: onLoadMore
                )
                .padding(.vertical, 16)
            }
        }
    }

    private func rows(_ recipes: [LibraryRecipe]) -> some View {
        ForEach(Array(recipes.enumerated()), id: \.element.id) { offset, recipe in
            link(recipe) {
                LibraryRow(
                    title: recipe.title,
                    category: recipe.category,
                    method: recipe.method,
                    tags: recipe.tags.map(\.badge),
                    versionCount: recipe.versionCount,
                    toTestCount: recipe.toTestCount,
                    bestRating: recipe.bestRating,
                    favorite: recipe.favorite,
                    cover: recipe.cover,
                    showsRule: offset > 0
                )
            }
        }
    }

    private func link(_ recipe: LibraryRecipe, @ViewBuilder label: () -> some View) -> some View {
        NavigationLink(value: RecipeRoute.recipe(id: recipe.id)) {
            label()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("recipe-row-\(recipe.id)")
        .onAppear { onPrefetch(recipe.id) }
    }
}

#if DEBUG
#Preview("Par mois") {
    NavigationStack {
        ScrollView {
            LibrarySection(recipes: Fixtures.libraryRecipes, grouping: .month, hasMore: true)
                .padding(.horizontal, 20)
        }
        .carnetPage()
    }
}

#Preview("Café") {
    NavigationStack {
        ScrollView {
            LibrarySection(recipes: Fixtures.coffeeRecipes, grouping: .method)
                .padding(.horizontal, 20)
        }
        .carnetPage()
    }
}
#endif
