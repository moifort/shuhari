import SwiftUI

/// The oven settings a version bakes at, read the way the cook sets the dials: the
/// heating function, the temperature, then how it ends — a timer, a probe target,
/// or both. `big` enlarges everything for the hands-busy execution mode.
/// Primitive-first: no domain struct crosses this boundary, the page above formats
/// the values.
struct OvenProfileSection: View {
    /// One profile's worth of already-formatted values.
    struct Item {
        /// The heating function, written out ("Chaleur tournante") — or the dish an
        /// assisted programme runs ("Quiche et tarte fine"). One line, always: the
        /// mode is a value like the temperature is, never a value plus a caption.
        var program: String
        /// The SF Symbol of that function, chosen by the page.
        var programIcon: String
        /// The dial temperature, written out ("180 °C").
        var temperature: String
        /// The cooking time, written out ("25 min"). nil on a probe cook.
        var duration: String?
        /// The probe target, written out ("63 °C"). nil when there is no probe.
        var core: String?

        var summary: String { "\(program) · \(settings)" }

        var settings: String {
            [temperature, duration, core.map { "sonde \($0)" }]
                .compactMap { $0 }
                .joined(separator: " · ")
        }
    }

    var identity: RecipeIdentity? = nil
    let item: Item
    var big: Bool = false
    /// The connected oven's CTA. nil when this account owns no oven, and the section
    /// then shows the settings alone — which is all it ever showed before an oven
    /// was connected.
    var start: Start?
    /// What to select on the appliance when the cooking cannot be started from here,
    /// written out ("Sélectionne « Quiche et tarte fine » sur l’écran du four").
    /// Mutually exclusive with `start`: an oven's own programme is refused as a
    /// command, so the row that would light it gives way to the one that says where
    /// it does start.
    var onAppliance: String?

    /// What it takes to start the cooking from here.
    struct Start {
        /// The oven's own doing, written out ("Cuisson en cours · 12 min"). nil
        /// when it is idle.
        var running: String?
        var isStarting: Bool
        /// Opens on the confirmation — the debug gallery's `oven-confirm`.
        var confirming = false
        var error: ErrorPresenter? = nil
        var onStart: () -> Void
    }

    @State private var showsOven = false

    var body: some View {
        Button { showsOven = true } label: {
            HStack(spacing: 14) {
                Image(systemName: item.programIcon).foregroundStyle(Carnet.accent)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Four · \(item.program)").font(big ? .title3 : .headline)
                    Text(start?.running ?? item.settings)
                        .font(.subheadline)
                        .foregroundStyle(Carnet.muted)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Carnet.muted)
            }
            .frame(minHeight: 48)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("oven-profile")
        .sheet(isPresented: $showsOven) {
            OvenPage(identity: identity, item: item, start: start, onAppliance: onAppliance)
        }
    }
}

#Preview("Minuteur") {
    List {
        OvenProfileSection(
            item: .init(
                program: "Chaleur tournante",
                programIcon: "fan",
                temperature: "180 °C",
                duration: "25 min"
            )
        )
    }
}

#Preview("Sonde") {
    List {
        OvenProfileSection(
            item: .init(
                program: "Sole et voûte",
                programIcon: "thermometer.medium",
                temperature: "160 °C",
                duration: nil,
                core: "63 °C"
            )
        )
    }
}

#Preview("Cuisson assistée") {
    List {
        OvenProfileSection(
            item: .init(
                program: "Quiche et tarte fine",
                programIcon: "wand.and.stars",
                temperature: "180 °C",
                duration: "35 min"
            ),
            onAppliance: "Sélectionne « Quiche et tarte fine » sur l’écran du four."
        )
    }
}

#Preview("Cuisson assistée inconnue") {
    List {
        OvenProfileSection(
            item: .init(
                program: "Cuisson assistée",
                programIcon: "wand.and.stars",
                temperature: "180 °C",
                duration: "45 min"
            ),
            onAppliance: "Cette cuisson assistée se lance sur l’écran du four."
        )
    }
}

#Preview("Four connecté") {
    List {
        OvenProfileSection(
            item: .init(
                program: "Chaleur tournante",
                programIcon: "fan",
                temperature: "180 °C",
                duration: "30 min"
            ),
            start: .init(running: nil, isStarting: false, onStart: {})
        )
    }
}

#Preview("Cuisson en cours") {
    List {
        OvenProfileSection(
            item: .init(
                program: "Chaleur tournante",
                programIcon: "fan",
                temperature: "180 °C",
                duration: "30 min"
            ),
            start: .init(running: "Cuisson en cours · 12 min", isStarting: false, onStart: {})
        )
    }
}

#Preview("Mode exécution") {
    List {
        OvenProfileSection(
            item: .init(
                program: "Gril",
                programIcon: "flame",
                temperature: "220 °C",
                duration: "8 min"
            ),
            big: true
        )
    }
}
