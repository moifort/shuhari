import SwiftUI

extension EnvironmentValues {
    @Entry var recipeImportPresented: Binding<Bool>?
}

/// A library home screen: the paginated recipe library. Pure presentation —
/// navigation, pagination and API calls are owned by `HomeView` (cooking) and
/// `CoffeeView`. The library is a server-sorted, infinitely scrolling page
/// (`library` + the `library*` flags and callbacks).
struct HomePage: View {
    /// The tabs under the title, in primitives: the page knows it filters on
    /// *something* with a label, not whether that something is a lens, a dish course
    /// or a brew method. The first option is the whole library.
    struct Facet {
        struct Option: Identifiable {
            let id: String
            let label: String
            var systemImage: String? = nil
        }

        let options: [Option]
        /// The selected option's id — the first option's when nothing narrows.
        let selection: Binding<String>

        static let allID = LibraryLens.all.rawValue
    }

    /// The title search, in primitives. `results` is `nil` while nothing is typed —
    /// the library shows — and takes the list over as soon as something is.
    struct Search {
        let text: Binding<String>
        let results: [LibraryRecipe]?
        /// The index is still on its way: no results is not "nothing found" yet.
        var loading = false
    }

    let library: [LibraryRecipe]
    /// The library section axis: month of last update, dish course, or brew method.
    let libraryGrouping: LibraryGrouping
    let libraryLoading: Bool
    /// The library is on screen from the cache and bringing it up to date failed: a
    /// retry row leads the list. A refresh in flight draws nothing.
    var libraryRefreshFailed = false
    let libraryHasMore: Bool
    let libraryLoadMoreFailed: Bool
    let title: String
    /// The orders this tab offers — `RecipeSortOption.cooking` or `.coffee`.
    var sortOptions: [RecipeSortOption] = RecipeSortOption.cooking
    let sort: Binding<RecipeSortOption>
    let facet: Facet
    let search: Search
    /// Copy for the genuinely empty, unfiltered library — the first-run nudge.
    var emptyFirstRunTitle = "Ton premier plat"
    var emptyFirstRunMessage = "Rassemble tes recettes, une version à la fois."
    @Environment(\.recipeImportPresented) private var recipeImportPresented
    let onSettings: () -> Void
    var onPrefetch: (String) -> Void = { _ in }
    var onLoadMore: () async -> Void = {}
    /// Retry a refresh that failed, from the leading row.
    var onRefresh: () async -> Void = {}

    @State private var searchOpen = false
    @FocusState private var searchFocused: Bool

    private var isSearchShown: Bool { searchOpen || !search.text.wrappedValue.isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                if !isSearchShown {
                    FacetTabs(
                        options: facet.options.map {
                            FacetTabs.Option(id: $0.id, label: $0.label, systemImage: $0.systemImage)
                        },
                        selection: facet.selection
                    )
                    .padding(.top, 18)
                    .padding(.bottom, 19)
                }
                content
                    .padding(.horizontal, 20)
                    .padding(.top, isSearchShown ? 16 : 0)
            }
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(alignment: .top) {
            if let photo = library.lazy.compactMap(\.cover).first?.photo {
                Haze(photo: photo).ignoresSafeArea()
            }
        }
        .background(Carnet.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - Header

    /// The serif title with the glass group of search and sort, and the settings
    /// circle — or, while searching, the search field in their place.
    @ViewBuilder
    private var header: some View {
        if isSearchShown {
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Carnet.muted)
                    TextField("Rechercher une recette", text: search.text)
                        .focused($searchFocused)
                        .submitLabel(.search)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("library-search-field")
                    if !search.text.wrappedValue.isEmpty {
                        Button { search.text.wrappedValue = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(Carnet.muted)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Effacer")
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 44)
                .glassEffect(.regular.interactive(), in: .capsule)

                Button("Annuler") {
                    search.text.wrappedValue = ""
                    searchOpen = false
                    searchFocused = false
                }
                .fontWeight(.medium)
                .foregroundStyle(Carnet.ink)
                .accessibilityIdentifier("library-search-cancel")
            }
            .padding(.top, 20)
        } else {
            HStack(alignment: .center, spacing: 10) {
                Text(title)
                    .font(Carnet.libraryTitle)
                    .tracking(-2.3)
                    .foregroundStyle(Carnet.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("library-title")
                Spacer(minLength: 8)
                GlassEffectContainer {
                    HStack(spacing: 0) {
                        Button {
                            searchOpen = true
                            searchFocused = true
                        } label: {
                            Image(systemName: "magnifyingglass")
                                .frame(width: 42, height: 44)
                        }
                        .accessibilityIdentifier("library-search-button")
                        .accessibilityLabel("Rechercher")
                        sortMenu
                    }
                    .font(.body.weight(.medium))
                    .foregroundStyle(Carnet.ink)
                    .padding(.horizontal, 4)
                    .glassEffect(.regular.interactive(), in: .capsule)
                }
                Button(action: onSettings) {
                    GlassCircle(systemImage: "gearshape")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home-settings-button")
                .accessibilityLabel("Réglages")
            }
        }
    }

    private var sortMenu: some View {
        Menu {
            Picker("Trier", selection: sort) {
                ForEach(sortOptions) { option in
                    Label(option.label, systemImage: option.icon).tag(option)
                }
            }
        } label: {
            Image(systemName: "slider.horizontal.3")
                .frame(width: 42, height: 44)
        }
        .accessibilityLabel("Trier")
        .accessibilityIdentifier("library-sort-menu")
    }

    // MARK: - Content

    /// Empty-library copy. A facet that yields nothing (a lens, a dish course, a brew
    /// method) isn't a first-run state — the library may well hold other recipes — so
    /// only the genuinely empty, unfiltered one nudges the user to import.
    private var emptyState: (title: String, symbol: String, message: String) {
        switch facet.selection.wrappedValue {
        case Facet.allID:
            (emptyFirstRunTitle, "book.closed", emptyFirstRunMessage)
        case LibraryLens.favorites.rawValue:
            ("Aucun favori", "heart", "Touche le cœur d’une recette pour la retrouver ici.")
        case LibraryLens.toTest.rawValue:
            ("Rien à tester", "flask", "Accepte une proposition : la version à cuisiner t’attendra ici.")
        default:
            ("Rien ici", "tray", "Aucune recette dans cette catégorie pour l’instant.")
        }
    }

    @ViewBuilder
    private var content: some View {
        if let results = search.results {
            if results.isEmpty, search.loading {
                ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
            } else if results.isEmpty {
                ContentUnavailableView.search(text: search.text.wrappedValue)
                    .padding(.top, 20)
            } else {
                LibrarySection(recipes: results, grouping: .course, leadsWithTiles: false)
            }
        } else if isSearchShown {
            Text("Cherche parmi toutes les recettes de l’onglet, par leur titre.")
                .font(.subheadline)
                .foregroundStyle(Carnet.muted)
                .padding(.top, 8)
        } else if library.isEmpty {
            if libraryLoading {
                // Cold functions make the first load slow: the looping flask
                // (fill → boil away → refill) owns the wait instead of a bare spinner.
                VStack(spacing: 16) {
                    LiquidFlask(size: 80, tint: Carnet.ink)
                    Text("Chargement des recettes…")
                        .font(.subheadline)
                        .foregroundStyle(Carnet.muted)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 80)
                .accessibilityIdentifier("library-loading")
            } else {
                VStack(spacing: 16) {
                    Image(systemName: emptyState.symbol)
                        .font(.title)
                        .foregroundStyle(Carnet.accent)
                        .frame(width: 76, height: 76)
                        .background(Carnet.soft, in: .circle)
                    SectionTitle(emptyState.title)
                    Text(emptyState.message)
                        .font(.subheadline)
                        .foregroundStyle(Carnet.muted)
                    if facet.selection.wrappedValue == Facet.allID, let recipeImportPresented {
                        Button("Importer", systemImage: "plus") {
                            recipeImportPresented.wrappedValue = true
                        }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .accessibilityIdentifier("empty-import-button")
                    }
                }
                .multilineTextAlignment(.center)
                .foregroundStyle(Carnet.ink)
                .frame(maxWidth: .infinity)
                .padding(.top, 92)
                .accessibilityIdentifier("library-empty")
            }
        } else {
            VStack(spacing: 0) {
                // Leads the rows the failed refresh left in place, never replaces them.
                if libraryRefreshFailed {
                    RefreshRow(onRetry: onRefresh).padding(.bottom, 10)
                }
                LibrarySection(
                    recipes: library,
                    grouping: libraryGrouping,
                    hasMore: libraryHasMore,
                    loadMoreFailed: libraryLoadMoreFailed,
                    onPrefetch: onPrefetch,
                    onLoadMore: onLoadMore
                )
            }
        }
    }
}

// MARK: - Search builder

extension HomePage.Search {
    /// Bridges the store's index entries to the page's rows.
    init(text: Binding<String>, entries: [LibraryIndexEntry]?, loading: Bool) {
        self.init(text: text, results: entries?.map(\.row), loading: loading)
    }

    /// No search going on — previews and gallery screens.
    static var idle: Self { Self(text: .constant(""), results: nil) }
}

// MARK: - Facet builders

extension HomePage.Facet {
    /// The lenses every tab opens with: Tout, Favoris, À tester.
    private static let lensOptions = [
        Option(id: LibraryLens.all.rawValue, label: LibraryLens.all.label),
        Option(id: LibraryLens.favorites.rawValue, label: LibraryLens.favorites.label, systemImage: "heart.fill"),
        Option(id: LibraryLens.toTest.rawValue, label: LibraryLens.toTest.label),
    ]

    /// One binding over a lens and a facet: picking one lets go of the other.
    private static func selection<Value: RawRepresentable<String> & Sendable>(
        lens: Binding<LibraryLens>,
        facet: Binding<Value?>
    ) -> Binding<String> {
        Binding(
            get: {
                if lens.wrappedValue != .all { return lens.wrappedValue.rawValue }
                return facet.wrappedValue?.rawValue ?? LibraryLens.all.rawValue
            },
            set: { id in
                if let picked = LibraryLens(rawValue: id) {
                    facet.wrappedValue = nil
                    lens.wrappedValue = picked
                } else {
                    lens.wrappedValue = .all
                    facet.wrappedValue = Value(rawValue: id)
                }
            }
        )
    }

    /// The cooking tab: the lenses, then the dish courses.
    static func course(
        lens: Binding<LibraryLens> = .constant(.all),
        selection: Binding<DishCategory?>
    ) -> Self {
        Self(
            options: lensOptions + DishCategory.allCases.map {
                Option(id: $0.rawValue, label: $0.pluralLabel)
            },
            selection: Self.selection(lens: lens, facet: selection)
        )
    }

    /// The coffee tab: the lenses, then the brew methods.
    static func method(
        lens: Binding<LibraryLens> = .constant(.all),
        selection: Binding<BrewMethod?>
    ) -> Self {
        Self(
            options: lensOptions + [LibraryLens.espressoGroup, .filterGroup, .milkGroup].map {
                Option(id: $0.rawValue, label: $0.label)
            } + [BrewMethod.moka, .aeropress, .frenchPress, .coldBrew, .other].map {
                Option(id: $0.rawValue, label: $0.label)
            },
            selection: Self.selection(lens: lens, facet: selection)
        )
    }
}

#if DEBUG
private struct HomePagePreview: View {
    @State private var sort: RecipeSortOption = .dishCategory
    @State private var category: DishCategory?

    var body: some View {
        NavigationStack {
            HomePage(
                library: Fixtures.libraryRecipes,
                libraryGrouping: sort == .lastModified ? .month : .course,
                libraryLoading: false,
                libraryHasMore: false,
                libraryLoadMoreFailed: false,
                title: "Cuisine",
                sort: $sort,
                facet: .course(selection: $category),
                search: .idle,
                onSettings: {}
            )
        }
    }
}

private struct CoffeePagePreview: View {
    @State private var sort: RecipeSortOption = .brewMethod
    @State private var method: BrewMethod?

    var body: some View {
        NavigationStack {
            HomePage(
                library: Fixtures.coffeeRecipes,
                libraryGrouping: sort == .lastModified ? .month : .method,
                libraryLoading: false,
                libraryHasMore: false,
                libraryLoadMoreFailed: false,
                title: "Café",
                sortOptions: RecipeSortOption.coffee,
                sort: $sort,
                facet: .method(selection: $method),
                search: .idle,
                onSettings: {}
            )
        }
    }
}

#Preview {
    HomePagePreview()
}

#Preview("Café") {
    CoffeePagePreview()
}

#Preview("Premier chargement") {
    NavigationStack {
        HomePage(
            library: [],
            libraryGrouping: .month,
            libraryLoading: true,
            libraryHasMore: false,
            libraryLoadMoreFailed: false,
            title: "Cuisine",
            sort: .constant(.lastModified),
            facet: .course(selection: .constant(nil)),
            search: .idle,
            onSettings: {}
        )
    }
}

#Preview("Chargement de plus") {
    NavigationStack {
        HomePage(
            library: Fixtures.libraryRecipes,
            libraryGrouping: .month,
            libraryLoading: false,
            libraryHasMore: true,
            libraryLoadMoreFailed: false,
            title: "Cuisine",
            sort: .constant(.lastModified),
            facet: .course(selection: .constant(nil)),
            search: .idle,
            onSettings: {}
        )
    }
}
#endif
