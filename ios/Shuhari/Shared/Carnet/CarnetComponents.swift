import SwiftUI
import UIKit

extension Carnet {
    /// The surface of a row group on a Carnet page — a step lighter than the paper.
    static let tint = dynamic(0xFFFEFA, 0x211E18)

    /// UIKit chrome that SwiftUI does not reach: the serif of the large navigation
    /// titles. Called once, from the app's init.
    @MainActor
    static func installAppearance() {
        let navigation = UINavigationBar.appearance()
        if let serif = UIFont(name: "IowanOldStyle-Roman", size: 40) {
            navigation.largeTitleTextAttributes = [
                .font: UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: serif),
                .kern: -1.2,
            ]
        }
        if let serif = UIFont(name: "IowanOldStyle-Roman", size: 19) {
            navigation.titleTextAttributes = [
                .font: UIFontMetrics(forTextStyle: .headline).scaledFont(for: serif),
            ]
        }
    }
}

// MARK: - Page

/// The paper under a scrolling page: a `List` or `Form` drops its grouped grey for
/// the notebook's paper, and its rows sit on the lighter tint.
struct CarnetPage: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(Carnet.paper.ignoresSafeArea())
    }
}

extension View {
    /// The Carnet paper behind a `List`, `Form` or scroll view.
    func carnetPage() -> some View { modifier(CarnetPage()) }

    /// A row group on a Carnet page.
    func carnetRow() -> some View { listRowBackground(Carnet.tint) }
}

/// A page title set in the serif, 44 pt — the head of a pushed page.
struct PageTitle: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(Carnet.pageTitle)
                .tracking(-1.2)
                .foregroundStyle(Carnet.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Carnet.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A block's head: its name in the serif over a rule, with an optional control at
/// the end of the line (a stepper, a "Modifier").
struct BlockHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(Carnet.sectionTitle)
                    .tracking(-0.9)
                    .foregroundStyle(Carnet.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 12)
                trailing
            }
            Rectangle().fill(Carnet.rule).frame(height: 1)
        }
    }
}

extension BlockHeader where Trailing == EmptyView {
    init(title: String) {
        self.init(title: title) { EmptyView() }
    }
}

/// A list section's title in the serif — "Ingrédients", "Étapes", "Conseils" — the
/// notebook's headings, never the system's small capitals.
struct SectionTitle: View {
    let title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(Carnet.sectionTitle)
            .tracking(-0.9)
            .foregroundStyle(Carnet.ink)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A label and its value on one line, the label muted and the value in the ink,
/// over a hairline — the grammar of every fact list on a page (Grains, Eau, Type…).
struct PairRow: View {
    let label: String
    let value: String
    var showsRule = true

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .foregroundStyle(Carnet.muted)
            Spacer(minLength: 12)
            Text(value)
                .fontWeight(.semibold)
                .foregroundStyle(Carnet.ink)
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
        .padding(.vertical, 11)
        .overlay(alignment: .bottom) {
            if showsRule { Rectangle().fill(Carnet.line).frame(height: 1) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The one primary action of a page, a full-width band at the bottom: the accent
/// fill, the label and its symbol — or a spinner while the network works.
struct BandButton: View {
    let title: String
    var systemImage: String? = nil
    var isRunning = false
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if isRunning {
                    ProgressView().tint(Carnet.onAccent)
                } else if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(Carnet.onAccent)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Carnet.accentFill.opacity(isEnabled ? 1 : 0.45), in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled || isRunning)
    }
}

extension View {
    /// Pins a `BandButton` to the bottom of a page, over the content.
    func bandAction(
        _ title: String,
        systemImage: String? = nil,
        isRunning: Bool = false,
        isEnabled: Bool = true,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        safeAreaInset(edge: .bottom) {
            BandButton(
                title: title,
                systemImage: systemImage,
                isRunning: isRunning,
                isEnabled: isEnabled,
                action: action
            )
            .accessibilityIdentifier(identifier)
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 6)
            .background {
                LinearGradient(
                    stops: [
                        .init(color: Carnet.paper.opacity(0), location: 0),
                        .init(color: Carnet.paper, location: 0.22),
                        .init(color: Carnet.paper, location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
            }
        }
    }
}

/// A round glass control — back, heart, the "more" menu — floating over a photo or
/// the paper. Native Liquid Glass, never a re-skin.
struct GlassCircle: View {
    let systemImage: String
    var tint: Color? = nil

    var body: some View {
        Image(systemName: systemImage)
            .font(.body.weight(.semibold))
            .foregroundStyle(tint ?? Carnet.ink)
            .frame(width: 44, height: 44)
            .glassEffect(.regular.interactive(), in: .circle)
    }
}

/// Underline tabs over a hairline — the library's lenses (Tout, Favoris, À tester,
/// then the courses or brew methods). Scrolls sideways when they overflow.
struct FacetTabs: View {
    struct Option: Identifiable, Hashable {
        let id: String
        let label: String
        var systemImage: String? = nil
    }

    let options: [Option]
    @Binding var selection: String

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 25) {
                    ForEach(options) { option in
                        tab(option).id(option.id)
                    }
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Carnet.line).frame(height: 1).padding(.horizontal, 20)
            }
            .onChange(of: selection) { _, id in
                withAnimation { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }

    private func tab(_ option: Option) -> some View {
        let isOn = option.id == selection
        return Button {
            selection = option.id
        } label: {
            HStack(spacing: 5) {
                if let systemImage = option.systemImage {
                    Image(systemName: systemImage).font(.caption)
                }
                Text(option.label)
            }
            .font(.subheadline.weight(isOn ? .semibold : .medium))
            .foregroundStyle(isOn ? Carnet.ink : Carnet.muted)
            .padding(.bottom, 12)
            .overlay(alignment: .bottom) {
                if isOn { Rectangle().fill(Carnet.ink).frame(height: 2) }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier("library-facet-\(option.id)")
    }
}

/// The mark a recipe wears in the library: a red heart for a favourite, else its
/// best rating as one star and a figure.
struct RecipeFlag: View {
    let favorite: Bool
    let bestRating: Int?

    var body: some View {
        if favorite {
            Image(systemName: "heart.fill")
                .foregroundStyle(Carnet.heart)
                .accessibilityLabel("Favori")
        } else if let bestRating {
            HStack(spacing: 3) {
                Image(systemName: "star.fill").font(.caption)
                Text("\(bestRating)")
            }
            .fontWeight(.semibold)
            .foregroundStyle(Carnet.rating)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Meilleure note \(bestRating) sur 5")
        }
    }
}

/// A recipe named on a page that is about it — a mini photo, its title and a line
/// under it ("Version 3", "À vérifier").
struct RecipeIdentity: View {
    let title: String
    var subtitle: String? = nil
    var cover: Cover? = nil
    var placeholderSymbol: String? = "fork.knife"
    var sourceImage: UIImage? = nil

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if let sourceImage {
                    Color.clear.overlay { Image(uiImage: sourceImage).resizable().scaledToFill() }
                } else {
                    CoverView(cover: cover, placeholderSymbol: placeholderSymbol, markStyle: .icon)
                }
            }
                .frame(width: 52, height: 52)
                .clipShape(.rect(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Carnet.ink)
                    .lineLimit(2)
                if let subtitle {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(Carnet.muted)
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

extension RecipeIdentity {
    init(recipe: Recipe, version: RecipeVersion? = nil) {
        let shown = version ?? recipe.versionToOpen
        self.init(title: recipe.title, subtitle: "Version \(shown.number)", cover: recipe.heroCover(for: shown))
    }
}

/// A quoted note — the cook's remark on an attempt, an AI rationale — on the soft
/// wash with the accent rule on its leading edge.
struct RemarkCard: View {
    var label: String? = nil
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let label {
                Text(label)
                    .font(.caption.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(0.4)
                    .foregroundStyle(Carnet.accent)
            }
            Text(text)
                .font(Carnet.serif(17, relativeTo: .body))
                .foregroundStyle(Carnet.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Carnet.soft, in: .rect(cornerRadius: 16))
        .overlay(alignment: .leading) {
            UnevenRoundedRectangle(topLeadingRadius: 16, bottomLeadingRadius: 16)
                .fill(Carnet.accent)
                .frame(width: 3)
        }
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Composants") {
    ScrollView {
        VStack(alignment: .leading, spacing: 22) {
            PageTitle(title: "Aperçu", subtitle: "À vérifier")
            RecipeIdentity(title: "Quiche aux légumes", subtitle: "Version 2", cover: Cover(source: .recipe, photo: .bundled("carnet-sample-5852247")))
            BlockHeader(title: "Grains")
            PairRow(label: "Origine", value: "Éthiopie")
            PairRow(label: "Torréfaction", value: "Claire · J+14")
            RemarkCard(label: "Remarque", text: "Un peu trop acide, viser 30 s.")
            HStack { RecipeFlag(favorite: true, bestRating: 5); RecipeFlag(favorite: false, bestRating: 4) }
            HStack { GlassCircle(systemImage: "chevron.left"); GlassCircle(systemImage: "heart.fill", tint: Carnet.heart) }
        }
        .padding(Carnet.margin)
    }
    .carnetPage()
    .bandAction("Valider", systemImage: "checkmark", identifier: "preview-band") {}
}
#endif
