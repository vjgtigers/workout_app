import SwiftUI
import WorkoutCore

/// Highlights what a set of exercises works: one exercise, a block or a whole workout.
struct MuscleSheet: View {
    @Environment(\.dismiss) private var dismiss

    let title: String
    let exercises: [Exercise]
    @State private var selected: Muscle?

    private var load: [Muscle: Double] { MuscleLoad.highlight(exercises) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                BodyExplorerView(highlight: load, selected: $selected, detail: exerciseNames)
                MuscleChips(title: "Main", color: BodyColors.worked(MuscleLoad.primary),
                            muscles: muscles(at: MuscleLoad.primary), selected: $selected)
                MuscleChips(title: "Supporting", color: BodyColors.worked(MuscleLoad.secondary),
                            muscles: muscles(at: MuscleLoad.secondary), selected: $selected)
            }
            .padding(.bottom, 8)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        // Dragging turns the body, so it must not also pull the sheet closed.
        .interactiveDismissDisabled()
    }

    private func muscles(at level: Double) -> [Muscle] {
        let load = load
        return Muscle.allCases.filter { load[$0] == level }
    }

    private func exerciseNames(using muscle: Muscle) -> String {
        exercises
            .filter { $0.primaryMuscles.contains(muscle) || $0.secondaryMuscles.contains(muscle) }
            .map(\.name)
            .joined(separator: ", ")
    }
}

/// A scrolling row of muscle names; tapping one selects it on the body. The dot beside the title
/// is the color those muscles have on the body.
private struct MuscleChips: View {
    let title: String
    let color: UIColor
    let muscles: [Muscle]
    @Binding var selected: Muscle?

    var body: some View {
        if !muscles.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ColorDot(color: color)
                    Text(title).font(.caption).foregroundStyle(.secondary)
                    ForEach(muscles) { muscle in
                        Button(muscle.name) { selected = selected == muscle ? nil : muscle }
                            .tint(selected == muscle ? Color.teal : Color.accentColor)
                    }
                }
                .font(.footnote)
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .padding(.horizontal)
            }
        }
    }
}
