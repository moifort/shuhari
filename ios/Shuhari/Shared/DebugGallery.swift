#if DEBUG
import SwiftUI

/// Debug-only screen gallery: renders any page with `Fixtures` data, without a
/// server or a signed-in user. Launch the app with `-gallery <screen>` (backed
/// by the `gallery` UserDefault) to jump straight to a screen — used to review
/// the design in the simulator and to capture screenshots.
struct DebugGallery: View {
    let screen: String
    /// Every gallery screen gets a store: the ones that present the Premium sheet
    /// read it from the environment, and an unconfigured one simply sells nothing.
    @State private var subscription = SubscriptionStore()
    /// Likewise for the session: screens that show the account read it from the
    /// environment, and with nobody signed in they simply show no address.
    @State private var authSession = AuthSession()

    var body: some View {
        Group {
            if screen.hasPrefix("cuisine") || ["coffee", "coffee-recent", "empty"].contains(screen) {
                ContentView(galleryScreen: screen)
            } else {
                gallery
            }
        }
        .environment(subscription)
        .environment(authSession)
    }

    private static let sampleQuota = QuotaState(
        isPremium: false,
        imports: .init(used: 2, limit: 3, remaining: 1),
        iterations: .init(used: 5, limit: 5, remaining: 0),
        renewsOn: Date(timeIntervalSince1970: 1_798_761_600)
    )

    /// The 77 screens of the Carnet board. The scaling regression fixture is test-only.
    static let screens = [
        "root", "cuisine", "cuisine-recent", "cuisine-search", "cuisine-refresh-failed",
        "cuisine-paginating", "cuisine-loading", "empty", "coffee", "coffee-recent", "coffee-milk",
        "recipe", "recipe-component", "component", "link-recipe", "link-candidates", "link-weight",
        "unlink", "recipe-oven", "recipe-oven-probe", "oven-start", "oven-confirm", "oven-assisted",
        "oven-running", "oven-starting", "oven-activity", "recipe-thermomix", "recipe-coffee",
        "recipe-coffee-v60", "recipe-fresh", "recipe-delete", "recipe-copy", "history", "attempt",
        "attempt-pending", "capture", "proposal", "proposal-thermomix", "proposal-coffee",
        "tips-section", "tips-proposal", "new-recipe", "to-test", "to-test-empty", "recipe-edit",
        "recipe-edit-thermomix", "recipe-edit-oven", "recipe-edit-oven-copy", "recipe-edit-coffee",
        "recipe-edit-fresh", "recipe-edit-blank", "viewfinder", "composer", "composer-empty",
        "composer-coffee", "import-preview", "import-preview-thermomix", "import-preview-coffee",
        "import-preview-coffee-empty", "import-preview-coffee-milk", "ai-thinking",
        "import-nothing-found", "import-error", "import-resumed", "import-quota-exhausted",
        "import-premium-required", "login", "settings", "settings-data", "changelog",
        "account-delete", "logout", "restore", "quota", "quota-premium", "premium", "premium-live",
    ]

    @ViewBuilder
    private var gallery: some View {
        switch screen {
        case "root":
            ContentView(galleryScreen: "cuisine")
        case "home":
            ContentView(galleryScreen: "cuisine")
        case "ingredients-edit-bread":
            BreadEditGallery()
        case "recipe-scaling":
            RecipeDetailGalleryScreen(recipe: Fixtures.bourguignon)
        case "recipe":
            RecipeDetailGalleryScreen(recipe: Fixtures.spaghetti)
        case "recipe-component":
            RecipeDetailGalleryScreen(recipe: Fixtures.ravioli)
        case "link-recipe", "link-candidates":
            NavigationStack {
                LinkCandidateList(
                    candidates: [
                        .init(id: Fixtures.dough.id, title: Fixtures.dough.title,
                              cover: Fixtures.dough.cover, count: Fixtures.dough.versions.count),
                    ] + Fixtures.libraryRecipes.prefix(4).map {
                        .init(id: $0.id, title: $0.title, cover: $0.cover, count: $0.versionCount)
                    },
                    linkedIds: screen == "link-candidates" ? [Fixtures.dough.id] : [],
                    onPick: { _ in }
                )
            }
        case "link-weight":
            NavigationStack {
                LinkWeightForm(
                    title: Fixtures.doughComponent.title,
                    cover: Fixtures.dough.cover,
                    ingredients: Fixtures.doughComponent.ingredients.map { ($0.name, $0.quantity) },
                    initialScale: Fixtures.doughComponent.scale,
                    onConfirm: { _ in }
                )
            }
        case "recipe-oven":
            RecipeDetailGalleryScreen(recipe: Fixtures.quiche)
        case "recipe-oven-probe":
            RecipeDetailGalleryScreen(recipe: Fixtures.herbTart)
        case "oven-start":
            OvenSectionGalleryScreen(running: nil)
        case "oven-assisted":
            OvenSectionGalleryScreen(running: nil, assisted: true)
        case "oven-running":
            OvenSectionGalleryScreen(running: "Cuisson en cours · 12 min")
        case "oven-starting":
            OvenSectionGalleryScreen(running: nil, isStarting: true)
        case "recipe-thermomix":
            RecipeDetailGalleryScreen(recipe: Fixtures.risotto)
        case "recipe-coffee":
            RecipeDetailGalleryScreen(recipe: Fixtures.espresso)
        case "recipe-coffee-v60":
            RecipeDetailGalleryScreen(recipe: Fixtures.v60)
        case "recipe-fresh":
            RecipeDetailGalleryScreen(recipe: Fixtures.freshImport)
        case "recipe-delete":
            RecipeDetailGalleryScreen(recipe: Fixtures.spaghetti, startOnDeleteConfirm: true)
        case "recipe-copy":
            RecipeDetailGalleryScreen(recipe: Fixtures.spaghetti, startOnCopyPrompt: true)
        case "history":
            Color.clear
                .sheet(isPresented: .constant(true)) {
                    HistorySheet(recipe: Fixtures.spaghetti, onRecord: {}, onSelect: { _ in })
                }
        case "attempt":
            RecipeDetailGalleryScreen(recipe: Fixtures.spaghetti, focusVersionNumber: 3)
        case "attempt-pending":
            RecipeDetailGalleryScreen(recipe: Fixtures.spaghetti, focusVersionNumber: 4)
        // In its sheet, at the height the flow opens it — the form is only ever
        // read through that window, so reviewing it outside of one proves nothing.
        case "capture":
            Color.clear
                .sheet(isPresented: .constant(true)) {
                    NavigationStack {
                        CapturePage(identity: RecipeIdentity(recipe: Fixtures.spaghetti), isSaving: false, onSave: { _ in })
                    }
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
                }
        case "proposal":
            NavigationStack {
                ProposalPage(
                    proposal: Fixtures.spaghettiProposal,
                    cover: Fixtures.spaghetti.cover,
                    nextVersionNumber: 4,
                    baseIngredients: Fixtures.spaghetti.versionToOpen.ingredients,
                    baseMiseEnPlace: Fixtures.spaghetti.versionToOpen.miseEnPlace,
                    baseSteps: Fixtures.spaghetti.versionToOpen.content.stepsWithSettings,
                    baseTips: Fixtures.spaghetti.versionToOpen.tips,
                    isWorking: false,
                    suggestedRecipeTitle: Fixtures.spaghetti.title,
                    onClose: {},
                    onValidate: { _ in },
                    onCreateRecipe: { _, _ in }
                )
            }
        case "proposal-thermomix":
            NavigationStack {
                ProposalPage(
                    proposal: Fixtures.proposalThermomix,
                    cover: Fixtures.risotto.cover,
                    nextVersionNumber: 3,
                    baseIngredients: Fixtures.risottoV2.ingredients,
                    baseSteps: Fixtures.risottoV2.content.stepsWithSettings,
                    baseTips: Fixtures.risottoV2.tips,
                    isWorking: false,
                    suggestedRecipeTitle: Fixtures.risotto.title,
                    onClose: {},
                    onValidate: { _ in },
                    onCreateRecipe: { _, _ in }
                )
            }
        case "proposal-coffee":
            NavigationStack {
                CoffeeProposalPage(
                    proposal: Fixtures.proposalCoffee,
                    cover: Fixtures.v60.cover,
                    nextVersionNumber: 3,
                    baseParameters: Fixtures.v60V2.content.coffeeParameters ?? .empty,
                    baseTips: Fixtures.v60V2.tips,
                    vocabulary: Fixtures.coffeeVocabulary,
                    isWorking: false,
                    suggestedRecipeTitle: Fixtures.v60.title,
                    onClose: {},
                    onValidate: { _ in },
                    onCreateRecipe: { _, _ in }
                )
            }
        case "tips-section":
            // The recipe sheet's closing section on its own — it sits below the steps,
            // too far down the sheet to be seen without scrolling.
            CarnetList(title: "Conseils", cover: Fixtures.spaghetti.cover) {
                RecipeIdentity(recipe: Fixtures.spaghetti)
                TipsSection(tips: Fixtures.spaghetti.versionToOpen.tips)
                // A version with no tips renders no section at all.
                TipsSection(tips: [])
            }
        case "tips-proposal":
            NavigationStack {
                TipsProposalPage(
                    identity: RecipeIdentity(recipe: Fixtures.spaghetti),
                    proposedTips: Fixtures.spaghetti.versionToOpen.tips,
                    baseTips: Fixtures.bourguignonV3.tips,
                    isWorking: false,
                    onClose: {},
                    onValidate: { _ in }
                )
            }
        case "to-test":
            Color.clear
                .sheet(isPresented: .constant(true)) {
                    ToTestSheet(identity: RecipeIdentity(recipe: Fixtures.spaghetti), onHistory: {}, versions: Fixtures.spaghetti.versionsToTest, onSelect: { _ in })
                }
        case "to-test-empty":
            Color.clear
                .sheet(isPresented: .constant(true)) {
                    ToTestSheet(identity: RecipeIdentity(recipe: Fixtures.spaghetti), onHistory: {}, versions: [], onSelect: { _ in })
                }
        // The one edit surface, in the states worth looking at: a dish, a Thermomix
        // recipe and its machine settings, a bake, a coffee, and a version fresh out
        // of an import with nothing filled in yet.
        case "recipe-edit":
            RecipeEditGalleryScreen(recipe: Fixtures.spaghetti, version: Fixtures.spaghetti.versionToOpen)
        case "recipe-edit-thermomix":
            RecipeEditGalleryScreen(recipe: Fixtures.risotto, version: Fixtures.risottoV2)
        case "recipe-edit-oven":
            RecipeEditGalleryScreen(recipe: Fixtures.quiche, version: Fixtures.quicheV1)
        // The connected oven is set right now: the section offers to copy its dials.
        case "recipe-edit-oven-copy":
            RecipeEditGalleryScreen(
                recipe: Fixtures.quiche,
                version: Fixtures.quicheV1,
                applianceSettings: OvenSettings(
                    program: .steamCombi,
                    temperature: 180,
                    duration: 25,
                    core: nil
                )
            )
        case "recipe-edit-coffee":
            RecipeEditGalleryScreen(recipe: Fixtures.v60, version: Fixtures.v60V2)
        case "recipe-edit-fresh":
            RecipeEditGalleryScreen(recipe: Fixtures.freshImport, version: Fixtures.freshImportV1)
        // Every section empty at once: the import recognised nothing, and this sheet
        // is the only place any of it can be written.
        case "recipe-edit-blank":
            RecipeEditGalleryScreen(recipe: Fixtures.blankImport, version: Fixtures.blankImportV1, blank: true)
        case "viewfinder":
            ZStack {
                PhotoView(photo: .bundled("carnet-sample-5852247")).ignoresSafeArea()
                ViewfinderOverlay()
            }
        case "composer":
            ComposerGalleryScreen()
        case "composer-empty":
            ComposerGalleryScreen(photoCount: 0, text: "")
        case "composer-coffee":
            ComposerGalleryScreen(photoCount: 0, text: "", flow: .coffee)
        case "import-preview":
            NavigationStack {
                ImportPreviewPage(analysis: Fixtures.quicheAnalysis, sourceImage: UIImage(named: "carnet-sample-5852247.jpg"), isSaving: false, onCancel: {}, onSave: { _ in })
            }
        case "import-preview-thermomix":
            NavigationStack {
                ImportPreviewPage(analysis: Fixtures.importAnalysisThermomix, sourceImage: UIImage(named: "carnet-sample-7883782.jpg"), isSaving: false, onCancel: {}, onSave: { _ in })
            }
        case "import-preview-coffee":
            NavigationStack {
                CoffeeImportPreviewPage(
                    analysis: Fixtures.importAnalysisCoffee,
                    vocabulary: Fixtures.coffeeVocabulary,
                    sourceImage: UIImage(named: "carnet-sample-8742029.jpg"),
                    isSaving: false,
                    onCancel: {},
                    onSave: { _ in }
                )
            }
        case "import-preview-coffee-empty":
            NavigationStack {
                CoffeeImportPreviewPage(
                    analysis: Fixtures.importAnalysisCoffeeSparse,
                    vocabulary: Fixtures.coffeeVocabulary,
                    sourceImage: UIImage(named: "carnet-sample-9501561.jpg"),
                    isSaving: false,
                    onCancel: {},
                    onSave: { _ in }
                )
            }
        case "import-preview-coffee-milk":
            NavigationStack {
                CoffeeImportPreviewPage(
                    analysis: Fixtures.importAnalysisCoffeeMilk,
                    vocabulary: Fixtures.coffeeVocabulary,
                    sourceImage: UIImage(named: "carnet-sample-30119453.jpg"),
                    isSaving: false,
                    onCancel: {},
                    onSave: { _ in }
                )
            }
        case "ai-thinking":
            ImportReviewSheet(galleryPhase: .analyzing, sourceImage: UIImage(named: "carnet-sample-5852247.jpg"))
        case "import-nothing-found":
            ImportReviewSheet(galleryPhase: .nothingFound)
        case "login":
            LoginView()
        case "settings":
            SettingsHomeView(initialQuota: Self.sampleQuota)
        case "settings-data":
            NavigationStack {
                ImportExportSettingsView()
            }
        case "quota":
            QuotaGalleryScreen()
        case "quota-premium":
            QuotaGalleryScreen(isPremium: true)
        case "premium":
            Color.clear
                .sheet(isPresented: .constant(true)) {
                    PremiumSheet(galleryOffers: Fixtures.premiumOffers)
                }
        case "premium-live":
            Color.clear
                .sheet(isPresented: .constant(true)) {
                    PremiumSheet(galleryOffers: [])
                }
        case "import-resumed":
            ImportComposerSheet(draft: .gallery) { _ in }
        case "import-quota-exhausted":
            ImportReviewSheet(galleryPhase: .quotaExhausted)
        case "import-premium-required":
            ImportReviewSheet(galleryPhase: .premiumRequired)
        case "oven-activity":
            OvenActivityGalleryScreen()
        // The eleven screens the Carnet board adds to the catalogue.
        case "coffee-milk":
            RecipeDetailGalleryScreen(recipe: Fixtures.flatWhite)
        case "import-error":
            ImportReviewSheet(galleryPhase: .failed)
        case "new-recipe":
            NavigationStack {
                ProposalPage(
                    proposal: Fixtures.spaghettiProposal,
                    cover: Fixtures.spaghetti.cover,
                    nextVersionNumber: 4,
                    baseIngredients: Fixtures.spaghetti.versionToOpen.ingredients,
                    baseMiseEnPlace: Fixtures.spaghetti.versionToOpen.miseEnPlace,
                    baseSteps: Fixtures.spaghetti.versionToOpen.content.stepsWithSettings,
                    baseTips: Fixtures.spaghetti.versionToOpen.tips,
                    isWorking: false,
                    suggestedRecipeTitle: Fixtures.spaghetti.title,
                    startOnRecipeTitle: true,
                    onClose: {},
                    onValidate: { _ in },
                    onCreateRecipe: { _, _ in }
                )
            }
        case "component":
            RecipeDetailGalleryScreen(recipe: Fixtures.dough)
        case "unlink":
            RecipeDetailGalleryScreen(recipe: Fixtures.ravioli, startOnUnlink: Fixtures.doughComponent.id)
        case "oven-confirm":
            OvenSectionGalleryScreen(running: nil, confirming: true)
        case "changelog":
            NavigationStack {
                ChangelogListView(galleryEntries: [
                    .init(version: "1.2", date: Fixtures.date, notes: ["Recettes liées", "Édition complète", "Profils de café"]),
                    .init(version: "1.1", date: Fixtures.date.addingTimeInterval(-86400 * 10), notes: ["Un carnet pour le café", "Import composé"]),
                ])
            }
        case "account-delete":
            SettingsHomeView(openingOn: .deleteAccount, initialQuota: Self.sampleQuota)
        case "logout":
            SettingsHomeView(openingOn: .signOut, initialQuota: Self.sampleQuota)
        case "restore":
            NavigationStack {
                ImportExportSettingsView(galleryRestoring: URL(fileURLWithPath: "/tmp/shuhari-export.json"))
            }
        default:
            ContentUnavailableView(
                "Écran inconnu : \(screen)",
                systemImage: "questionmark.square.dashed",
                description: Text("Écrans : " + Self.screens.joined(separator: ", "))
            )
        }
    }
}

/// The settings' subscription section, offline: the free plan with one import
/// left and the iteration meter spent, or the unlimited Premium plan.
private struct QuotaGalleryScreen: View {
    var isPremium = false

    var body: some View {
        NavigationStack {
            CarnetList(title: "Réglages") {
                QuotaSection(
                    isPremium: isPremium,
                    meters: [
                        .init(
                            title: "Imports IA",
                            icon: "square.and.arrow.down",
                            used: isPremium ? 12 : 2,
                            limit: isPremium ? nil : 3
                        ),
                        .init(
                            title: "Itérations IA",
                            icon: "sparkles",
                            used: isPremium ? 47 : 5,
                            limit: isPremium ? nil : 5
                        ),
                    ],
                    renewsOn: Date(timeIntervalSince1970: 1_785_542_400)
                )
            }
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// The full recipe sheet coordinator (`RecipeDetailView`) over a fixture, so the
/// gallery can exercise the floating action bar and its sheets offline. Owns the
/// navigation path the coordinator writes into.
/// The oven section as the recipe sheet renders it once an oven is connected —
/// the settings plus the CTA, in its three states. Offline, hands-on: no server.
private struct OvenSectionGalleryScreen: View {
    var running: String?
    var isStarting = false
    /// The version bakes on one of the oven's own programmes: the mode row names the
    /// dish it runs, and the CTA gives way to what to select on the appliance.
    var assisted = false
    /// Opens on the confirmation before the oven is started.
    var confirming = false

    var body: some View {
        OvenPage(
            identity: RecipeIdentity(recipe: Fixtures.quiche),
            item: .init(program: assisted ? "Quiche et tarte fine" : "Chaleur tournante",
                        programIcon: assisted ? "wand.and.stars" : "fan",
                        temperature: "180 °C", duration: "35 min"),
            start: assisted ? nil : .init(running: running, isStarting: isStarting, confirming: confirming, onStart: {}),
            onAppliance: assisted ? "Sélectionne « Quiche et tarte fine » sur l’écran du four." : nil
        )
    }
}

/// The edit sheet over a fixture recipe, presented the way the menu presents it —
/// the sheet IS the screen here, so nothing is rendered under it.
private struct RecipeEditGalleryScreen: View {
    let recipe: Recipe
    let version: RecipeVersion
    /// What the connected oven is set to right now. nil is the ordinary case: no
    /// oven, no copy row.
    var applianceSettings: OvenSettings?
    var blank = false

    private var draft: RecipeDraft {
        var draft = RecipeDraft(recipe: recipe, version: version)
        if blank {
            draft.title = ""
            draft.category = .main
        }
        return draft
    }

    var body: some View {
        Color.clear
            .sheet(isPresented: .constant(true)) {
                RecipeEditSheet(
                    initial: draft,
                    versionNumber: version.number,
                    vocabulary: Fixtures.coffeeVocabulary,
                    applianceSettings: applianceSettings,
                    cover: recipe.heroCover(for: version)
                ) { _ in }
            }
    }
}

private struct RecipeDetailGalleryScreen: View {
    let recipe: Recipe
    /// When set, focuses that version (the attempt view: orange banner + change dots).
    let focusVersionNumber: Int?
    /// Opens straight on the delete dialog (version vs whole recipe).
    let startOnDeleteConfirm: Bool
    /// Opens straight on the copy prompt (the displayed version becomes a recipe).
    let startOnCopyPrompt: Bool
    /// Opens straight on the confirmation of letting go of that link.
    let startOnUnlink: String?
    @State private var path = NavigationPath()
    /// The flow's state, seeded with the fixture: offline, and shared with the
    /// version screens the sheets push, exactly as a tab shares it.
    @State private var store: RecipeStore

    init(
        recipe: Recipe,
        focusVersionNumber: Int? = nil,
        startOnDeleteConfirm: Bool = false,
        startOnCopyPrompt: Bool = false,
        startOnUnlink: String? = nil
    ) {
        self.recipe = recipe
        self.startOnUnlink = startOnUnlink
        self.focusVersionNumber = focusVersionNumber
        self.startOnDeleteConfirm = startOnDeleteConfirm
        self.startOnCopyPrompt = startOnCopyPrompt
        self._store = State(initialValue: RecipeStore(previewRecipe: recipe))
    }

    var body: some View {
        NavigationStack(path: $path) {
            RecipeDetailView(
                previewRecipe: recipe,
                store: store,
                path: $path,
                focusVersionNumber: focusVersionNumber,
                startOnDeleteConfirm: startOnDeleteConfirm,
                startOnCopyPrompt: startOnCopyPrompt,
                startOnUnlink: startOnUnlink
            )
            .recipeFlow(store: store, path: $path, onReload: {}, onDelete: { _ in }, onDeleteVersion: { _, _ in })
        }
    }
}

/// The notebook tab with its sectioned library — needs local state for the sort, so
/// it lives in its own view. Opens filed by course, as the app does, the rows in the
/// order the server hands them (favourites first, then by best rating); the sort
/// picker is live, so both section axes (course, month) are reachable.
/// `refreshFailed` shows the cached library when the relaunch's refresh never landed,
/// the retry row leading it.
/// `hasMore` closes the list with the pagination spinner.
private struct BreadEditGallery: View {
    @State private var draft = IngredientListDraft(Fixtures.breadIngredients)

    var body: some View {
        NavigationStack {
            CarnetList(title: "Modifier") { IngredientsEditSection(draft: $draft) }
        }
    }
}

struct CuisineGalleryScreen: View {
    @State private var sort: RecipeSortOption
    @State private var searchText: String
    private let refreshFailed: Bool
    private let hasMore: Bool
    private let loading: Bool
    private let empty: Bool

    init(
        sort: RecipeSortOption = .dishCategory,
        searchText: String = "",
        refreshFailed: Bool = false,
        hasMore: Bool = false,
        loading: Bool = false,
        empty: Bool = false
    ) {
        self._sort = State(initialValue: sort)
        self._searchText = State(initialValue: searchText)
        self.refreshFailed = refreshFailed
        self.hasMore = hasMore
        self.loading = loading
        self.empty = empty
    }

    @State private var lens: LibraryLens = .all
    @State private var category: DishCategory?

    private var library: [LibraryRecipe] {
        GalleryLibrary.filtered(Fixtures.libraryRecipes, lens: lens, sort: sort) {
            category == nil || $0.category == category
        }
    }

    var body: some View {
        NavigationStack {
            HomePage(
                library: loading || empty ? [] : (hasMore ? Array(library.prefix(4)) : library),
                libraryGrouping: sort == .lastModified ? .month : .course,
                libraryLoading: loading,
                libraryRefreshFailed: refreshFailed,
                libraryHasMore: hasMore,
                libraryLoadMoreFailed: false,
                title: "Cuisine",
                sortOptions: RecipeSortOption.cooking,
                sort: $sort,
                facet: .course(lens: $lens, selection: $category),
                // The real matcher over the rows above, so typing in the gallery
                // searches for real.
                search: GalleryLibrary.search($searchText, in: Fixtures.libraryRecipes),
                onSettings: {}
            )
        }
    }
}

/// The library tabs of the gallery work offline: the lenses and facets filter the
/// fixture rows the way the store filters the index.
private enum GalleryLibrary {
    static func filtered(
        _ rows: [LibraryRecipe],
        lens: LibraryLens,
        sort: RecipeSortOption,
        facet: (LibraryRecipe) -> Bool
    ) -> [LibraryRecipe] {
        let kept = rows.filter { row in
            lens == .all ? facet(row) : lens.includes(row)
        }
        return sort == .lastModified ? LibraryLens.ordered(kept, by: sort) : kept
    }

    static func search(_ text: Binding<String>, in rows: [LibraryRecipe]) -> HomePage.Search {
        HomePage.Search(
            text: text,
            entries: text.wrappedValue.isEmpty ? nil : LibraryIndexEntry.matching(
                text.wrappedValue,
                in: rows.map(LibraryIndexEntry.init(row:))
            ),
            loading: false
        )
    }
}

/// What a closed analysis hands back to the import: the text and the photos that
/// were sent, as JPEG data. The composer must reopen holding exactly this.
extension ImportDraft {
    static var gallery: ImportDraft {
        let photos = [UIImage(named: "carnet-sample-5852247.jpg")?.jpegData(compressionQuality: 0.8)].compactMap { $0 }
        return ImportDraft(photos: photos, text: "Pour 4 personnes, cuisson au four à chaleur tournante.")
    }
}

/// The import composer, offline: the text and the attached photos that make one
/// import. A colour swatch stands in for a missing bundled photo.
private struct ComposerGalleryScreen: View {
    @State private var text: String
    @State private var photos: [ImportComposer.Photo]
    private let flow: ImportFlow

    init(
        photoCount: Int = 1,
        text: String = "Pour 4 personnes, cuisson au four à chaleur tournante.",
        flow: ImportFlow = .cooking
    ) {
        self.flow = flow
        self._text = State(initialValue: text)
        self._photos = State(initialValue: (0..<photoCount).map { index in
            ImportComposer.Photo(id: UUID(), image: UIImage(named: "carnet-sample-5852247.jpg") ?? Self.swatch(index))
        })
    }

    private static func swatch(_ index: Int) -> UIImage {
        let colors: [UIColor] = [.systemBrown, .systemTeal, .systemIndigo]
        return UIGraphicsImageRenderer(size: CGSize(width: 144, height: 144)).image { context in
            colors[index % colors.count].setFill()
            context.fill(CGRect(x: 0, y: 0, width: 144, height: 144))
        }
    }

    var body: some View {
        ImportComposer(
            text: $text,
            flow: flow,
            photos: photos,
            remainingSlots: 6 - photos.count,
            isLoadingPhoto: false,
            onAddFromLibrary: {},
            onAddFromCamera: {},
            onRemove: { id in photos.removeAll { $0.id == id } },
            onCancel: {},
            onAnalyze: {}
        )
    }
}

/// The coffee tab, offline: the library grouped by brewing method, or by month
/// under the "Dernière modification" sort.
struct CoffeeGalleryScreen: View {
    @State private var sort: RecipeSortOption
    @State private var lens: LibraryLens = .all
    @State private var method: BrewMethod?
    @State private var searchText = ""

    init(sort: RecipeSortOption = .brewMethod) {
        self._sort = State(initialValue: sort)
    }

    var body: some View {
        NavigationStack {
            HomePage(
                library: GalleryLibrary.filtered(Fixtures.coffeeRecipes, lens: lens, sort: sort) {
                    method == nil || $0.method == method
                },
                libraryGrouping: sort == .lastModified ? .month : .method,
                libraryLoading: false,
                libraryHasMore: false,
                libraryLoadMoreFailed: false,
                title: "Café",
                sortOptions: RecipeSortOption.coffee,
                sort: $sort,
                facet: .method(lens: $lens, selection: $method),
                search: GalleryLibrary.search($searchText, in: Fixtures.coffeeRecipes),
                onSettings: {}
            )
        }
    }
}

/// The widget's real view over a blurred picture. The system activity is opt-in
/// so a tour of the gallery never replaces a cooking already on the lock screen.
private struct OvenActivityGalleryScreen: View {
    @State private var now = Date.now

    var body: some View {
        ZStack(alignment: .bottom) {
            PhotoView(photo: Fixtures.quiche.photo)
                .scaleEffect(1.15)
                .blur(radius: 24)
                .overlay(.black.opacity(0.35))
                .ignoresSafeArea()

            OvenActivityView(
                title: Fixtures.quiche.title,
                subtitle: "Chaleur tournante · 180 °C",
                programIcon: "fan",
                startedAt: now.addingTimeInterval(-18 * 60),
                endsAt: now.addingTimeInterval(12 * 60),
                isOver: false
            )
            .background(.regularMaterial, in: .rect(cornerRadius: 28))
            .padding(.horizontal, 18)
            .padding(.bottom, 40)
        }
        .task {
            guard UserDefaults.standard.bool(forKey: "startOvenActivity") else { return }
            OvenActivityController.start(
                title: Fixtures.quiche.title,
                oven: OvenState(
                    reachable: true,
                    remoteControlEnabled: true,
                    settings: OvenSettings(program: .convection, temperature: 180, duration: 30),
                    running: OvenRun(remaining: 12)
                )
            )
        }
    }
}
#endif
