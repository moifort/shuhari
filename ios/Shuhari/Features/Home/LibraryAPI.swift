import Apollo
import ApolloAPI
import Foundation

/// One page of the recipe library, mirroring the server's `Recipes` payload.
struct RecipePage: Sendable {
    let items: [LibraryRecipe]
    let hasMore: Bool
    let totalCount: Int
}

/// The paginated recipe library — the `recipes(...)` query: it scrolls infinitely
/// and sorts server-side, and is the sole read model of both the cooking notebook
/// and the coffee tab. Which tab is asking is `types`: the notebook reads
/// `RecipeType.cooking`, the coffee tab `[.coffee]`.
enum LibraryAPI {
    static func list(
        types: [RecipeType],
        category: DishCategory? = nil,
        method: BrewMethod? = nil,
        sort: RecipeSortOption,
        limit: Int,
        after: String?
    ) async throws -> RecipePage {
        let query = ShuhariGraphQL.RecipeListQuery(
            types: .some(types.map(\.graphQLValue)),
            category: category.map { .some($0.graphQLValue) } ?? .none,
            method: method.map { .some($0.graphQLValue) } ?? .none,
            sort: .some(.case(gqlSort(sort))),
            order: .some(.case(gqlOrder(sort))),
            limit: .some(limit),
            after: GraphQLHelpers.graphQLNullable(after)
        )
        let data = try await GraphQLHelpers.fetch(GraphQLClient.shared.apollo, query: query)
        let recipes = data.recipes
        return RecipePage(
            items: recipes.items.map { recipe in
                LibraryRecipe(
                    id: recipe.id,
                    title: recipe.title,
                    category: DishCategory(graphql: recipe.category),
                    method: BrewMethod(graphql: recipe.method),
                    tags: recipe.tags.map { Tag(label: $0.label, icon: TagIcon(graphql: $0.icon)) },
                    favorite: recipe.favorite,
                    versionCount: recipe.versionCount,
                    toTestCount: recipe.toTestCount,
                    bestRating: recipe.bestRating,
                    updatedAt: GraphQLHelpers.parseISO8601(recipe.updatedAt) ?? Date.distantPast,
                    cover: recipe.cover.flatMap {
                        Cover(source: $0.source, url: $0.url, thumbnailUrl: $0.thumbnailUrl)
                    }
                )
            },
            hasMore: recipes.hasMore,
            totalCount: recipes.totalCount
        )
    }
}

extension LibraryAPI {
    /// The notebook's index — every recipe of the tab in one light read, for the
    /// title search and the Favoris / À tester lenses. Asks for nothing a version
    /// holds: see `recipeIndex`.
    static func index(types: [RecipeType]) async throws -> [LibraryIndexEntry] {
        let query = ShuhariGraphQL.RecipeIndexQuery(types: .some(types.map(\.graphQLValue)))
        let data = try await GraphQLHelpers.fetch(GraphQLClient.shared.apollo, query: query)
        return data.recipeIndex.map { recipe in
            LibraryIndexEntry(
                id: recipe.id,
                title: recipe.title,
                category: DishCategory(graphql: recipe.category),
                method: BrewMethod(graphql: recipe.method),
                tags: recipe.tags.map { Tag(label: $0.label, icon: TagIcon(graphql: $0.icon)) },
                favorite: recipe.favorite,
                versionCount: recipe.versionCount,
                toTestCount: recipe.toTestCount,
                bestRating: recipe.bestRating,
                updatedAt: GraphQLHelpers.parseISO8601(recipe.updatedAt) ?? Date.distantPast,
                cover: recipe.cover.flatMap {
                    Cover(source: $0.source, url: nil, thumbnailUrl: $0.thumbnailUrl)
                }
            )
        }
    }
}

// MARK: - Mapping helpers

/// The category and method sorts are fixed business orders — the server ignores
/// `order` for them — but a valid value is still required on the wire.
private func gqlSort(_ sort: RecipeSortOption) -> ShuhariGraphQL.RecipeSort {
    switch sort {
    case .lastModified: .updatedAt
    case .dishCategory: .category
    case .brewMethod: .method
    }
}

private func gqlOrder(_ sort: RecipeSortOption) -> ShuhariGraphQL.SortOrder {
    switch sort {
    case .lastModified: .desc
    case .dishCategory: .desc
    case .brewMethod: .desc
    }
}
