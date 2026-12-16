import SwiftUI

/// The head of the recipe sheet: its picture full-bleed under the bar, fading into
/// the paper through a fog, the title set in the serif over the fade, and one line
/// of what the page shows — the version, its rating, how it is filed and the cooks
/// it still owes. A recipe without a picture keeps the title and the line on the
/// paper. A generated illustration is marked as such, never passed off as a cook.
/// Primitive-first.
struct RecipeHero: View {
    let title: String
    var cover: Cover? = nil
    let versionNumber: Int?
    var rating: Int? = nil
    /// How it is filed — the brew method, then the tags, by their words.
    var filing: [String] = []
    var toTestCount = 0
    /// The cook's remark on the version shown — quoted under the line.
    var remark: String? = nil
    /// Opens the versions — the "Version 3 ⌄" of the line. nil leaves it as text.
    var onVersions: (() -> Void)? = nil

    private var photoHeight: CGFloat { versionNumber == nil ? 310 : 418 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let cover {
                PhotoView(photo: cover.photo)
                    .frame(height: photoHeight)
                    .frame(maxWidth: .infinity)
                    .overlay { fog }
                    .overlay(alignment: .bottomLeading) {
                        VStack(alignment: .leading, spacing: 8) {
                            if cover.isGenerated { GeneratedPhotoLabel() }
                            titleText
                        }
                        .padding(.horizontal, Carnet.margin)
                        .padding(.bottom, 6)
                    }
                    .accessibilityIdentifier("recipe-hero-photo")
            } else {
                titleText
                    .padding(.horizontal, Carnet.margin)
                    .padding(.top, 110)
            }

            VStack(alignment: .leading, spacing: 16) {
                if let versionNumber { meta(versionNumber) }
                if let remark, !remark.isEmpty {
                    RemarkCard(label: "Remarque", text: remark)
                }
            }
            .padding(.horizontal, Carnet.margin)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var titleText: some View {
        Text(title)
            .font(Carnet.pageTitle)
            .tracking(-1.3)
            .foregroundStyle(Carnet.ink)
            .lineLimit(3)
            .minimumScaleFactor(0.75)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("recipe-title")
    }

    /// The photo melts into the paper: a blur that grows towards the bottom, then the
    /// paper itself, so the title reads on any picture.
    private var fog: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .mask(LinearGradient(
                    stops: [.init(color: .clear, location: 0.5), .init(color: .black, location: 0.88)],
                    startPoint: .top,
                    endPoint: .bottom
                ))
            LinearGradient(
                stops: [
                    .init(color: Carnet.paper.opacity(0), location: 0.45),
                    .init(color: Carnet.paper.opacity(0.85), location: 0.86),
                    .init(color: Carnet.paper, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .allowsHitTesting(false)
    }

    /// "Version 3 ⌄ · ★ 5 · Espresso · 1 à tester".
    private func meta(_ versionNumber: Int) -> some View {
        ViewThatFits(in: .horizontal) {
            metaLine(versionNumber, inlineFiling: true)
                .fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: 6) {
                metaLine(versionNumber, inlineFiling: false)
                if !filing.isEmpty {
                    Text(filing.joined(separator: " · "))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .font(.footnote)
        .foregroundStyle(Carnet.muted)
        .accessibilityElement(children: .contain)
    }

    private func metaLine(_ versionNumber: Int, inlineFiling: Bool) -> some View {
        HStack(spacing: 7) {
            Group {
                if let onVersions {
                    Button(action: onVersions) {
                        HStack(spacing: 3) {
                            Text("Version \(versionNumber)")
                            Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("recipe-version-button")
                    .accessibilityHint("Affiche toutes les versions")
                } else {
                    Text("Version \(versionNumber)")
                }
            }
            .fontWeight(.semibold)
            .foregroundStyle(Carnet.ink)

            if let rating {
                Dot()
                HStack(spacing: 3) {
                    Image(systemName: "star.fill").font(.caption2)
                    Text("\(rating)")
                }
                .fontWeight(.semibold)
                .foregroundStyle(Carnet.accent)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Note \(rating) sur 5")
            }
            if inlineFiling && !filing.isEmpty {
                Dot()
                Text(filing.joined(separator: " · "))
            }
            if toTestCount > 0 {
                Dot()
                Text("\(toTestCount) à tester")
                    .fontWeight(.semibold)
                    .foregroundStyle(Carnet.ink)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

#if DEBUG
#Preview("Photo") {
    ScrollView {
        RecipeHero(
            title: "Espresso Guji",
            cover: Fixtures.sample(9501561),
            versionNumber: 3,
            rating: 5,
            filing: ["Espresso"],
            toTestCount: 1,
            remark: "Un peu court, viser 30 s.",
            onVersions: {}
        )
    }
    .ignoresSafeArea(edges: .top)
    .carnetPage()
}

#Preview("Illustration") {
    ScrollView {
        RecipeHero(title: "Tarte aux herbes", cover: Fixtures.sample(37271781, .illustration), versionNumber: 1)
    }
    .ignoresSafeArea(edges: .top)
    .carnetPage()
}

#Preview("Sans image") {
    ScrollView {
        RecipeHero(title: "Bœuf bourguignon", versionNumber: 3, rating: 4, filing: ["Invités"])
    }
    .carnetPage()
}
#endif
