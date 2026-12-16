import SwiftUI

/// One of the two recipes that open a library, drawn large: its cover, 186 pt high,
/// with its mark (heart or best rating) on a glass pill in the corner, and its title
/// set in the serif under it. Alone on its line it takes the whole width.
struct LibraryTile: View {
    let title: String
    let category: DishCategory
    var method: BrewMethod? = nil
    var tags: [TagBadge] = []
    let versionCount: Int
    var toTestCount = 0
    let bestRating: Int?
    var favorite = false
    var cover: Cover? = nil
    var height: CGFloat = 186

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CoverView(cover: cover, placeholderSymbol: method?.iconName ?? category.iconName)
                .frame(height: height)
                .frame(maxWidth: .infinity)
                .clipShape(.rect(cornerRadius: 20))
                .overlay(alignment: .topTrailing) {
                    if favorite || bestRating != nil {
                        RecipeFlag(favorite: favorite, bestRating: bestRating)
                            .font(.footnote)
                            .frame(minWidth: 29, minHeight: 29)
                            .padding(.horizontal, favorite ? 0 : 8)
                            .glassEffect(.regular, in: .capsule)
                            .padding(11)
                    }
                }

            VStack(alignment: .leading, spacing: 7) {
                Text(title)
                    .font(Carnet.tileTitle)
                    .tracking(-0.7)
                    .foregroundStyle(Carnet.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                RecipeSubtitle(versionCount: versionCount, toTestCount: toTestCount, tags: tags, font: .footnote)
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview {
    HStack(alignment: .top, spacing: 14) {
        LibraryTile(title: "Espresso Guji", category: .drink, method: .espresso, versionCount: 4, toTestCount: 1, bestRating: 5, favorite: true, cover: Cover(source: .attempt, photo: .bundled("carnet-sample-9501561")))
        LibraryTile(title: "V60 de Colombie", category: .drink, method: .v60, versionCount: 3, bestRating: 4, cover: Cover(source: .recipe, photo: .bundled("carnet-sample-10540803")))
    }
    .padding(20)
    .background(Carnet.paper)
}
#endif
