import SwiftUI

/// The recipe's oven profile. A running timer is the appliance's own report,
/// which may belong to another recipe. Never infer progress from a recipe duration.
struct OvenPage: View {
    let identity: RecipeIdentity?
    let item: OvenProfileSection.Item
    let start: OvenProfileSection.Start?
    let onAppliance: String?

    @State private var fallbackError = ErrorPresenter()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    PageTitle(title: start?.running == nil ? "Four" : "Cuisson en cours")
                    identity
                    dial
                    PairRow(label: "Programme", value: item.program)
                    if let duration = item.duration { PairRow(label: "Durée", value: duration) }
                    if let core = item.core { PairRow(label: "Sonde", value: core) }
                    if let onAppliance {
                        Label(onAppliance, systemImage: "hand.tap")
                            .accessibilityIdentifier("oven-start-on-appliance")
                    } else if start != nil && start?.running == nil {
                        Text("Vérifie que le plat est bien dans le four.")
                    }
                }
                .padding(.horizontal, Carnet.margin)
                .foregroundStyle(Carnet.ink)
            }
            .carnetPage()
            .errorAlert(start?.error ?? fallbackError)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer", systemImage: "xmark") { dismiss() }
                        .disabled(start?.isStarting == true)
                }
            }
            .safeAreaInset(edge: .bottom) {
                Group {
                    if let start, start.running == nil {
                        OvenStartButton(
                            summary: item.summary, isStarting: start.isStarting,
                            startConfirming: start.confirming, onStart: start.onStart
                        )
                    } else {
                        BandButton(title: "Revenir à la recette", systemImage: "arrow.left") { dismiss() }
                    }
                }
                .padding(.horizontal, 20)
            }
        }
        .interactiveDismissDisabled(start?.isStarting == true)
    }

    private var dial: some View {
        let assisted = onAppliance != nil
        let reading = start?.running ?? (assisted ? item.program : item.temperature)
        return VStack(spacing: 8) {
            Text(start?.running != nil ? "État du four" : (assisted ? "Programme" : "Température"))
                .font(.footnote)
                .foregroundStyle(Carnet.muted)
            Text(reading)
                .font(Carnet.serif(start?.running == nil && !assisted ? 48 : 25))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
            Text(start?.isStarting == true ? "Démarrage…" : (assisted ? "Assisté" : item.program))
                .font(.caption)
                .foregroundStyle(Carnet.muted)
        }
        .padding(22)
        .frame(width: 218, height: 218)
        .background { Circle().stroke(Carnet.accent, lineWidth: 5) }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Four") {
    OvenPage(identity: nil, item: .init(program: "Chaleur tournante", programIcon: "fan", temperature: "180 °C"),
             start: .init(isStarting: false, onStart: {}), onAppliance: nil)
}
