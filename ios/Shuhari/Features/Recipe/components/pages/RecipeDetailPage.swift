import SwiftUI

/// The recipe sheet, a notebook page: its picture full-bleed with the title in the
/// serif over it (`RecipeHero`), the ingredients and the best-rated version step by
/// step. Attempts live in the
/// history. Navigation and mutations are owned by `RecipeDetailView`.
///
/// It is a page to read: nothing on it corrects the recipe, and a section the
/// version carries nothing for is not rendered at all. Writing goes through
/// `RecipeEditSheet`, which the menu opens — one door in, so the sheet stays a
/// recipe and not a form. The one exception is the ephemeral resizing of the
/// quantities, a lens on what is stored rather than a write.
struct RecipeDetailPage: View {
    let recipe: Recipe
    /// When set, the recipe sheet renders THIS version instead of the best-rated one —
    /// the attempt view. Nil (the default) keeps the recipe sheet strictly unchanged.
    var focusVersion: RecipeVersion? = nil
    /// Ingredient names changed vs the previous version → orange dot.
    var modifiedIngredients: Set<String> = []
    /// Step indices changed vs the previous version → orange dot.
    var modifiedSteps: Set<Int> = []
    /// The change summary and rationale of the focused version, shown in the
    /// change card atop an attempt recipe sheet.
    var change: String? = nil
    var why: String? = nil
    /// The connected oven's CTA. nil when this account owns no oven, and the
    /// section then shows the settings alone.
    var ovenStart: OvenProfileSection.Start? = nil
    /// The recipes this one is made of, and the ones made of it — the two relation
    /// sections at the top of the sheet. Empty (the default) renders neither.
    var linkedRecipes: [LinkedRecipesSection.Item] = []
    var usedBy: [UsedBySection.Item] = []
    /// Opens a recipe on either side of a link — the coordinator is what knows at
    /// which weight. nil leaves both sections untappable, which is what the previews
    /// pass.
    var onOpenRelated: ((_ id: String) -> Void)? = nil
    /// Reopens the weight step, and lets go of a link. nil keeps the linked section
    /// read-only.
    var onEditWeight: ((_ id: String) -> Void)? = nil
    var onUnlink: ((_ id: String) -> Void)? = nil
    /// Opens every version — the "Version 3 ⌄" of the hero's line.
    var onVersions: (() -> Void)? = nil

    /// The weight the sheet opens at: 1 on a recipe opened on its own, the link's
    /// weight on one opened from the recipe that uses it. It is what "Réinitialiser"
    /// goes back to — landing on the stored quantities would drop what was asked for.
    var openedAt: Double = 1

    /// Ephemeral quantity scaling — of the ingredient list on a dish, of the four
    /// quantities a cup is brewed on for a coffee. It lives only while the
    /// sheet is open, the stored version is never rewritten. It holds on whichever
    /// version is on screen: a version waiting to be cooked is precisely the one a
    /// cook resizes, and the header says loudly enough (badge, tint, "Réinitialiser")
    /// that the list no longer reads as what the version stores.
    @State private var scaleFactor: Double = 1
    @State private var showsSteps = false
    @State private var checkedIngredients: Set<Int> = []

    private var hasInstructions: Bool {
        !displayedVersion.steps.isEmpty || !displayedVersion.miseEnPlace.isEmpty
    }

    /// The version the recipe sheet presents: the focused attempt version when set,
    /// otherwise the recipe's `versionToOpen`.
    private var displayedVersion: RecipeVersion {
        focusVersion ?? recipe.versionToOpen
    }

    var body: some View {
        List {
            hero
            Group {
                // The cautions of the version being read: they are carried from one
                // iteration to the next, so the banner follows what is on screen.
                WarningsBanner(warnings: displayedVersion.warnings)
                changeCard
                // What this recipe is made of, then what is made of it — both above the
                // shopping list, because they say what the sheet below is part of.
                LinkedRecipesSection(
                    items: linkedRecipes,
                    onOpen: { onOpenRelated?($0) },
                    onEditWeight: onEditWeight,
                    onUnlink: onUnlink
                )
                UsedBySection(items: usedBy, onOpen: { onOpenRelated?($0) })

                // A coffee is set by parameters, everything else by an ingredient list.
                // Both resize on the same factor: a cup is a ratio of dose, water, yield
                // and milk exactly as a dish is a ratio of its ingredients.
                if let parameters = displayedVersion.content.coffeeParameters {
                    CoffeeParametersSection(
                        parameters: parameters,
                        restDays: displayedVersion.restDays,
                        scale: $scaleFactor,
                        resetsTo: openedAt
                    )
                } else {
                    ovenSection
                    if displayedVersion.ingredients.isEmpty {
                        ReferenceVersionSection(version: displayedVersion, modified: modifiedSteps)
                    } else {
                        IngredientsSection(
                            ingredients: displayedVersion.ingredients,
                            modified: modifiedIngredients,
                            showsSteps: $showsSteps,
                            hasInstructions: hasInstructions,
                            checked: $checkedIngredients,
                            scale: $scaleFactor,
                            resetsTo: openedAt
                        )
                        if showsSteps {
                            ReferenceVersionSection(version: displayedVersion, modified: modifiedSteps)
                        }
                    }
                }
                TipsSection(tips: displayedVersion.tips)
            }
            .listRowBackground(Carnet.paper)
        }
        .listSectionSpacing(5)
        // The sheet opens at the weight it was reached at — the link's, or the
        // recipe's own quantities when it was opened on its own.
        .onAppear { scaleFactor = openedAt }
        // The factor never survives a version switch: the sheet lands back on the
        // quantities it opened at, for whatever version it now shows.
        .onChange(of: displayedVersion.number) {
            scaleFactor = openedAt
            showsSteps = false
            checkedIngredients.removeAll()
        }
        // Flat rows on the paper, edge to edge — a notebook page, not grouped cards.
        .listStyle(.grouped)
        .contentMargins(.top, 0, for: .scrollContent)
        .carnetPage()
        // The scroll surface extends underneath the two floating toolbar groups.
        // Fade only the rows behind them, leaving both controls fully interactive.
        .overlay {
            VStack(spacing: 0) {
                Spacer()
                LinearGradient(
                    stops: [
                        .init(color: Carnet.paper.opacity(0), location: 0),
                        .init(color: Carnet.paper.opacity(0.94), location: 0.53),
                        .init(color: Carnet.paper, location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: 116)
            }
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        }
        // The picture runs under the status bar and the glass buttons.
        .ignoresSafeArea(edges: .top)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
    }

    // MARK: - Oven

    // The oven settings, formatted here: the page is what knows how to write a
    // temperature in French, the section only lays out already-written values.
    @ViewBuilder
    private var ovenSection: some View {
        if let oven = displayedVersion.content.oven {
            OvenProfileSection(
                identity: RecipeIdentity(recipe: recipe, version: displayedVersion),
                item: .init(
                    // An assisted cooking is named by the dish it runs.
                    program: oven.program.label(assisted: oven.assisted),
                    programIcon: oven.program.iconName,
                    temperature: "\(oven.temperature) °C",
                    duration: oven.duration.map { "\($0) min" },
                    core: oven.core.map { "\($0) °C" }
                ),
                // The oven refuses its own programmes as a command, so this cooking
                // is never started from here — the CTA gives way to the programme to
                // select on the appliance.
                start: oven.program == .assisted ? nil : ovenStart,
                onAppliance: ovenStart != nil ? startOnAppliance(oven) : nil
            )
        }
    }

    /// What to select on the oven for a cooking the app cannot start. nil for every
    /// heating function, which the CTA starts itself. Named when the programme is
    /// known, so the cook looks for the same words the sheet shows above.
    private func startOnAppliance(_ oven: OvenProfile) -> String? {
        guard oven.program == .assisted else { return nil }
        let name = oven.program.label(assisted: oven.assisted)
        guard name != OvenProgram.assisted.label else {
            return "Cette cuisson assistée se lance sur l’écran du four."
        }
        return "Sélectionne « \(name) » sur l’écran du four."
    }

    // MARK: - Change card

    // What the focused version changes and why — the very card the AI proposal
    // showed before it was accepted. Only in focus mode: the plain recipe sheet
    // renders nothing.
    @ViewBuilder
    private var changeCard: some View {
        if focusVersion != nil {
            ChangeSummaryCard(summary: change, rationale: why)
        }
    }

    // MARK: - Hero

    // The picture and the title, as the first row of the list so they scroll with the
    // page; the row drops the insets and the card so the picture runs edge to edge. It
    // follows the version on screen: its photo, its number, its rating (a version
    // never cooked shows none) and the remark it was cooked with.
    private var hero: some View {
        Section {
            RecipeHero(
                title: recipe.title,
                cover: recipe.heroCover(for: displayedVersion),
                versionNumber: displayedVersion.number,
                rating: displayedVersion.rating,
                filing: [recipe.method?.label].compactMap { $0 } + recipe.tags.map(\.label),
                toTestCount: recipe.versionsToTest.count,
                remark: focusVersion?.remarks,
                onVersions: onVersions
            )
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }
}

#if DEBUG
#Preview("Plat — ouvre la mieux notée") {
    NavigationStack {
        RecipeDetailPage(recipe: Fixtures.bourguignon)
    }
}

#Preview("Thermomix — bannière d’avertissement") {
    NavigationStack {
        RecipeDetailPage(recipe: Fixtures.risotto)
    }
}

#Preview("Essai — v3 focalisée") {
    NavigationStack {
        RecipeDetailPage(
            recipe: Fixtures.bourguignon,
            focusVersion: Fixtures.bourguignonV3,
            modifiedIngredients: ["Vin rouge"],
            modifiedSteps: [],
            change: Fixtures.bourguignonV3.change,
            why: Fixtures.bourguignonV3.why
        )
    }
}
#endif
