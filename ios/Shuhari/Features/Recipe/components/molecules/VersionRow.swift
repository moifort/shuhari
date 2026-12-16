import SwiftUI

/// A numbered history entry with the version status or its change below the title.
/// A flask replaces the number when this version is waiting to be cooked.
struct VersionRow: View {
    let number: Int
    let change: String?
    let rating: Int?
    /// The version the recipe opens on, marked as the best when it has a rating.
    let isFocus: Bool
    /// Waiting to be cooked: the row wears a flask where a cooked version wears its
    /// stars — the two are exclusive, a version to cook has no rating yet.
    var toTest: Bool = false

    private var caption: String {
        if toTest { return "À tester" }
        if isFocus && rating != nil { return "Meilleure note" }
        if let change, !change.isEmpty { return change }
        return number == 1 ? "Recette initiale" : "Essai"
    }

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if toTest { Image(systemName: "flask") }
                else { Text("\(number)").font(Carnet.tileTitle) }
            }
            .foregroundStyle(Carnet.accent)
            .frame(width: 42, height: 42)
            .background(Carnet.soft, in: .circle)
            VStack(alignment: .leading, spacing: 4) {
                Text("Version \(number)").font(.headline).foregroundStyle(Carnet.ink)
                Text(caption).font(.footnote).foregroundStyle(Carnet.muted)
            }
            Spacer(minLength: 4)
            if let rating {
                RatingStars(rating: Double(rating))
                    .accessibilityLabel("Notée \(rating) sur 5")
            }
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(Carnet.muted)
        }
        .padding(.vertical, 6)
        // The row is the tap target of a button, and its middle is empty space: without
        // a shape of its own, only the drawn text and chips answer a tap and every tap
        // between them falls through — the version list looks like it ignores the pick.
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    List {
        VersionRow(number: 4, change: "Température 93 → 92 °C", rating: nil, isFocus: true, toTest: true)
        VersionRow(number: 3, change: "Mouture plus fine", rating: 4, isFocus: false)
        VersionRow(number: 1, change: nil, rating: 3, isFocus: false)
    }
}
