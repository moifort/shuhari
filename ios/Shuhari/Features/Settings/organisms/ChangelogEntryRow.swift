import SwiftUI

/// A changelog row: version number, date and the list of notes.
struct ChangelogEntryRow: View {
    let version: String
    let date: Date?
    let notes: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                SectionTitle("Version \(version)")
                Spacer()
                if let date {
                    Text(date.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            ForEach(Array(notes.enumerated()), id: \.offset) { _, note in
                Label(note, systemImage: "sparkle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .labelStyle(ChangelogBulletStyle())
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(Carnet.soft, in: .rect(cornerRadius: 16))
            }
        }
        .padding(.vertical, 4)
    }
}

private struct ChangelogBulletStyle: LabelStyle {
    @ScaledMetric(relativeTo: .footnote) private var bulletSize: CGFloat = 14

    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            configuration.icon.font(.system(size: bulletSize)).foregroundStyle(Carnet.accent)
            configuration.title
        }
    }
}

#Preview {
    List {
        ChangelogEntryRow(
            version: "1.3",
            date: Date(),
            notes: [
                "Import d’une recette par photo.",
                "Réglages Thermomix affichés étape par étape.",
            ]
        )
    }
}
