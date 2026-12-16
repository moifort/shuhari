import SwiftUI

/// A library row: the recipe's cover in a 78 pt rounded square, its title, a line
/// under it with the version count, the cooks it still owes and its tags' icons,
/// and ONE trailing mark — the favourite heart, or else its best rating ("the
/// highest star" across every version it ever cooked). The heart replaces the star
/// rather than joining it: "I would make this again" already says what a rating
/// would, and it is what the library ranks a favourite on.
///
/// Without a cover the square holds what the recipe is filed by — its course for a
/// dish, its brew method for a coffee — so the row still says what it is.
struct LibraryRow: View {
    let title: String
    let category: DishCategory
    /// Set on a coffee and on nothing else.
    var method: BrewMethod? = nil
    var tags: [TagBadge] = []
    let versionCount: Int
    /// How many of those versions are waiting to be cooked — `0` drops the count from
    /// the subtitle rather than writing "0 à tester".
    var toTestCount: Int = 0
    let bestRating: Int?
    var favorite: Bool = false
    var cover: Cover? = nil
    /// Draws the hairline above the text — every row but the first of a run.
    var showsRule = true

    var body: some View {
        HStack(spacing: 15) {
            CoverView(
                cover: cover,
                placeholderSymbol: method?.iconName ?? category.iconName,
                markStyle: .icon
            )
            .frame(width: 78, height: 78)
            .clipShape(.rect(cornerRadius: 20))

            HStack(alignment: .firstTextBaseline, spacing: 7) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.system(size: 18, weight: .semibold))
                        .tracking(-0.5)
                        .foregroundStyle(Carnet.ink)
                        .lineLimit(2)
                    RecipeSubtitle(versionCount: versionCount, toTestCount: toTestCount, tags: tags)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                RecipeFlag(favorite: favorite, bestRating: bestRating)
                    .font(.subheadline)
                    .frame(minWidth: 32, alignment: .trailing)
            }
            .frame(maxHeight: .infinity)
            .overlay(alignment: .top) {
                if showsRule {
                    Rectangle().fill(Carnet.line).frame(height: 1).offset(y: -10)
                }
            }
        }
        .frame(height: 78)
        .padding(.vertical, 10)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        var parts = [title, method?.label ?? category.label]
        if cover?.isGenerated == true { parts.append("illustration") }
        return parts.joined(separator: ", ")
    }
}

/// "4 versions · 1 à tester" and the tags that wear an icon — under a row's title
/// and a tile's. A tag without an icon has no room here; the recipe sheet shows it.
struct RecipeSubtitle: View {
    let versionCount: Int
    var toTestCount = 0
    var tags: [TagBadge] = []
    var font: Font = .subheadline

    var body: some View {
        HStack(spacing: 6) {
            Text("\(versionCount) version\(versionCount > 1 ? "s" : "")")
            if toTestCount > 0 {
                Dot()
                Text("\(toTestCount) à tester")
            }
            ForEach(tags) { tag in
                if let icon = tag.icon {
                    icon.font(.caption).accessibilityLabel(tag.label)
                }
            }
        }
        .font(font)
        .foregroundStyle(Carnet.muted)
        .lineLimit(1)
    }
}

/// The small round separator of a metadata line.
struct Dot: View {
    var body: some View {
        Circle().frame(width: 3, height: 3).opacity(0.68).accessibilityHidden(true)
    }
}

#if DEBUG
#Preview {
    VStack(spacing: 0) {
        LibraryRow(title: "Flat white", category: .drink, method: .flatWhite, versionCount: 3, bestRating: 4, cover: Cover(source: .attempt, photo: .bundled("carnet-sample-30119453")), showsRule: false)
        LibraryRow(title: "Sítio Boa Vista", category: .drink, method: .espresso, versionCount: 4, toTestCount: 1, bestRating: 5, favorite: true, cover: Cover(source: .recipe, photo: .bundled("carnet-sample-26651107")))
        LibraryRow(title: "Tarte au citron meringuée", category: .dessert, tags: [Tag(label: "Thermomix", icon: .thermomix).badge], versionCount: 1, toTestCount: 1, bestRating: 3, cover: Cover(source: .illustration, photo: .bundled("carnet-sample-37271781")))
        LibraryRow(title: "Velouté de courge", category: .soup, versionCount: 2, bestRating: nil)
    }
    .padding(.horizontal, 20)
    .background(Carnet.paper)
}
#endif
