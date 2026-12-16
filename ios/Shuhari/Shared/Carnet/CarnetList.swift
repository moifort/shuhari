import SwiftUI

/// A notebook page with native editing, swipe actions and keyboard navigation.
struct CarnetList<Content: View>: View {
    let title: String
    var cover: Cover? = nil
    var subtitle: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        List {
            Section {
                if let cover {
                    RecipeHero(title: title, cover: cover, versionNumber: nil)
                        .listRowInsets(EdgeInsets())
                } else {
                    PageTitle(title: title, subtitle: subtitle)
                        .padding(.top, 6)
                }
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            content
                .listRowBackground(Color.clear)
                .listRowSeparatorTint(Carnet.line)
        }
        .listStyle(.grouped)
        .listSectionSpacing(10)
        .contentMargins(.top, 0, for: .scrollContent)
        .carnetPage()
        .foregroundStyle(Carnet.ink)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .ignoresSafeArea(edges: cover == nil ? [] : .top)
    }
}

/// A section heading sharing the same rule as the text fields on the capture page.
struct CarnetSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        Section {
            content
        } header: {
            BlockHeader(title: title)
                .textCase(nil)
        }
    }
}

#Preview("Page du carnet") {
    NavigationStack {
        CarnetList(title: "Modifier") {
            CarnetSection(title: "Ingrédients") {
                PairRow(label: "Farine", value: "250 g")
            }
        }
    }
}
