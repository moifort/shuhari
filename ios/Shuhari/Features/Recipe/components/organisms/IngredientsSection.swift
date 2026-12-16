import SwiftUI

/// The recipe's shopping list, inline in the recipe sheet: name + quantity rows through
/// a small dedicated grid. Renders nothing when there are no ingredients (never
/// an empty section). Composes as a `Section` directly inside a `List`.
///
/// The list is always adjustable: scalable rows grow −/+ steppers, every quantity
/// renders through the factor, and the header grows a reset once the factor leaves
/// `resetsTo`. Resizing is a lens on what is stored and never a write, so it holds on
/// whichever version the sheet shows — the one waiting to be cooked as much as the one
/// already tried, whose change dots the steppers carry alongside.
struct IngredientsSection: View {
    let ingredients: [Ingredient]
    /// Names of ingredients changed vs the previous version — flagged with an
    /// orange dot. Empty (the default) renders exactly like the plain recipe sheet.
    var modified: Set<String> = []
    var showsSteps: Binding<Bool> = .constant(false)
    var hasInstructions = false
    @Binding var checked: Set<Int>
    /// The factor every quantity is rendered through, owned by the sheet so it dies
    /// with it.
    @Binding var scale: Double
    /// The factor "Réinitialiser" goes back to, and below which the header says
    /// nothing. 1 on a recipe opened on its own; the link's weight on one opened from
    /// the recipe that uses it — there, the stored quantities are not what was asked for.
    var resetsTo: Double = 1

    /// Rows whose quantity leads with a number — the ones a stepper can move.
    private var scalableRows: Set<Int> {
        Set(ingredients.indices.filter { QuantityScaling.isScalable(ingredients[$0].quantity) })
    }

    var body: some View {
        // Nothing to read, nothing to render: a recipe imported without a shopping
        // list shows no empty section, it is filled from the edit sheet.
        if !ingredients.isEmpty {
            Section {
                header
                    .listRowSeparator(.hidden)
                if !showsSteps.wrappedValue { grid }
            }
        }
    }

    private var grid: some View {
        IngredientsGrid(
            items: ingredients.map { ($0.name, QuantityScaling.scaled($0.quantity, by: scale)) },
            modified: modified,
            checked: $checked,
            steppable: scalableRows,
            scaledRows: scale == resetsTo ? [] : scalableRows,
            onStep: { index, direction in
                guard
                    let next = QuantityScaling.factorAfterStep(
                        on: ingredients[index].quantity,
                        from: scale,
                        direction: direction
                    )
                else { return }
                scale = next
            }
        )
    }

    private var header: some View {
        VStack(spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { tabs; Spacer(minLength: 0); multiplier }
                VStack(alignment: .leading, spacing: 10) { tabs; multiplier }
            }
            if scale != resetsTo {
                Button("Réinitialiser") { scale = resetsTo }
                    .font(.footnote.weight(.semibold))
                    .accessibilityIdentifier("ingredients-reset")
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            Rectangle().fill(Carnet.rule).frame(height: 1)
        }
        .buttonStyle(.plain)
    }

    private var tabs: some View {
        HStack(spacing: 14) {
            tab("Ingrédients", steps: false)
            if hasInstructions { tab("Étapes", steps: true) }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func tab(_ title: String, steps: Bool) -> some View {
        let active = showsSteps.wrappedValue == steps
        return Button(title) { showsSteps.wrappedValue = steps }
            .font(Carnet.serif(active ? 27 : 23))
            .foregroundStyle(active ? Carnet.ink : Carnet.muted)
            .frame(minHeight: 44)
            .overlay(alignment: .bottom) {
                if active { Rectangle().fill(Carnet.ink).frame(height: 2) }
            }
            .accessibilityAddTraits(active ? .isSelected : [])
            .accessibilityIdentifier(steps ? "recipe-steps-tab" : "recipe-ingredients-tab")
    }

    @ViewBuilder private var multiplier: some View {
        if !scalableRows.isEmpty {
            HStack(spacing: 0) {
                Button("Réduire", systemImage: "minus") { scale = max(0.25, scale - 0.25) }
                    .disabled(scale <= 0.25)
                    .frame(width: 38, height: 40)
                Text(QuantityScaling.factorLabel(scale)).monospacedDigit()
                Button("Augmenter", systemImage: "plus") { scale += 0.25 }
                    .frame(width: 38, height: 40)
            }
            .labelStyle(.iconOnly)
            .font(.subheadline.weight(.semibold))
            .fixedSize()
            .background(Carnet.soft, in: .capsule)
        }
    }
}

/// Each ingredient can be checked off independently. Tapping the name reveals
/// its native stepper for adjustment in the ingredient's own unit.
struct IngredientsGrid: View {
    let items: [(name: String, quantity: String)]
    /// Names to flag as changed. Empty (the default) keeps the exact plain-recipe-sheet
    /// `LabeledContent` layout — no leading dot, no shift.
    var modified: Set<String> = []
    @Binding var checked: Set<Int>
    @State private var adjusting: Int?
    /// Rows that grow a −/+ stepper — the ones whose quantity leads with a number.
    let steppable: Set<Int>
    /// Rows whose displayed quantity no longer matches the stored recipe — tinted
    /// with the changed accent.
    let scaledRows: Set<Int>
    /// Steps row `index` one tick up (+1) or down (−1).
    let onStep: (_ index: Int, _ direction: Int) -> Void

    var body: some View {
        ForEach(Array(items.enumerated()), id: \.offset) { index, item in
            row(index: index, item: item)
        }
    }

    private func row(index: Int, item: (name: String, quantity: String)) -> some View {
        let selected = checked.contains(index)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                quantity(item.quantity, index: index)
                    .font(.subheadline.weight(.semibold))
                    .frame(minWidth: 82, alignment: .leading)
                if modified.contains(item.name) {
                    Circle().fill(Theme.Status.changed).frame(width: 7, height: 7)
                }
                if steppable.contains(index) {
                    Button {
                        adjusting = adjusting == index ? nil : index
                    } label: {
                        Text(item.name).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(.rect)
                    }
                    .accessibilityHint("Ajuster la quantité")
                    .accessibilityIdentifier("ingredient-adjust-\(index)")
                } else {
                    Text(item.name).frame(maxWidth: .infinity, alignment: .leading)
                }
                Button {
                    if selected { checked.remove(index) } else { checked.insert(index) }
                } label: {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(selected ? Carnet.accent : Carnet.muted.opacity(0.55))
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .accessibilityLabel(item.name)
                .accessibilityValue(selected ? "Coché" : "À préparer")
                .accessibilityIdentifier("ingredient-check-\(index)")
            }
            .strikethrough(selected)
            .foregroundStyle(selected ? Carnet.muted : Carnet.ink)
            .buttonStyle(.plain)
            if adjusting == index {
                Stepper("Ajuster la recette", onIncrement: { onStep(index, 1) }, onDecrement: { onStep(index, -1) })
                    .font(.subheadline)
                    .accessibilityIdentifier("ingredient-stepper-\(index)")
            }
        }
        .listRowInsets(EdgeInsets(top: 2, leading: Carnet.margin, bottom: 2, trailing: 12))
    }

    private func quantity(_ text: String, index: Int) -> some View {
        Text(text)
            .monospacedDigit()
            .foregroundStyle(scaledRows.contains(index) ? AnyShapeStyle(Theme.Status.changed) : AnyShapeStyle(.primary))
            .accessibilityIdentifier("ingredient-quantity-\(index)")
    }
}

#if DEBUG
#Preview("Facteur 1") {
    @Previewable @State var factor: Double = 1
    List {
        IngredientsSection(ingredients: Fixtures.bourguignonV3.ingredients, checked: .constant([]), scale: $factor)
    }
}

#Preview("Facteur 0,7") {
    @Previewable @State var factor: Double = 0.7
    List {
        IngredientsSection(ingredients: Fixtures.bourguignonV3.ingredients, checked: .constant([]), scale: $factor)
    }
}

#Preview("Ligne non scalable") {
    @Previewable @State var factor: Double = 0.7
    List {
        IngredientsSection(
            ingredients: Fixtures.risottoV2.ingredients + [Ingredient(name: "Sel", quantity: "à goût")],
            checked: .constant([]),
            scale: $factor
        )
    }
}

#Preview("Version à tester — redimensionnée avec ses pastilles") {
    @Previewable @State var factor: Double = 0.5
    List {
        IngredientsSection(
            ingredients: Fixtures.bourguignonV3.ingredients,
            modified: ["Vin rouge"],
            checked: .constant([]),
            scale: $factor
        )
    }
}
#endif
