import SwiftUI
import WorkoutCore

/// The body by this week's training, by workout, or one muscle at a time.
struct BodyTabView: View {
    private enum Mode: String, CaseIterable, Identifiable {
        case week = "This week"
        case workout = "Workouts"
        case muscle = "Muscles"

        var id: String { rawValue }

        /// What the colors on the body mean in this mode.
        var meaning: BodyStyle.Meaning {
            switch self {
            case .week: return .weeklySets
            case .workout: return .roles
            case .muscle: return .choice
            }
        }
    }

    /// Something whose muscles can be shown: a saved workout or a single block.
    private struct Choice: Identifiable {
        let id: String
        let name: String
        let exercises: [Exercise]
    }

    @Environment(WorkoutStore.self) private var store
    @State private var mode = Mode.week
    @State private var selected: Muscle?
    @State private var choiceID: String?

    private var choices: [Choice] {
        let library = store.library
        let saved = store.data.routines.map {
            Choice(id: $0.id.uuidString, name: $0.name, exercises: library.exercises(in: $0))
        }
        let blocks = library.blocks.map {
            Choice(id: $0.id, name: $0.name, exercises: library.exercises(in: $0))
        }
        return saved + blocks
    }

    private var choice: Choice? {
        let choices = choices
        return choices.first { $0.id == choiceID } ?? choices.first
    }

    private var weeklySets: [Muscle: Double] {
        MuscleLoad.weeklySets(containing: store.today, logs: store.data.logs, library: store.library)
    }

    private var highlight: [Muscle: Double] {
        switch mode {
        case .week: return MuscleLoad.normalized(weeklySets)
        case .workout: return MuscleLoad.highlight(choice?.exercises ?? [])
        case .muscle: return selected.map { [$0: MuscleLoad.primary] } ?? [:]
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                Picker("Show", selection: $mode) {
                    ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                header
                BodyExplorerView(highlight: highlight, meaning: mode.meaning, selected: $selected, detail: detail)
            }
            .padding(.bottom, 8)
            .navigationTitle("Body")
            .navigationBarTitleDisplayMode(.inline)
            .activeWorkoutBar()
            .onChange(of: mode) { selected = nil }
        }
    }

    @ViewBuilder
    private var header: some View {
        switch mode {
        case .week:
            Text(weeklySets.isEmpty
                 ? "Finish a workout to see this week's training here."
                 : "Red muscles have had the most sets this week and yellow ones fewer. Tap one for its count.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        case .workout:
            Picker("Workout", selection: Binding(get: { choice?.id ?? "" }, set: { choiceID = $0 })) {
                ForEach(choices) { Text($0.name).tag($0.id) }
            }
        case .muscle:
            Menu {
                ForEach(BodyRegion.allCases) { region in
                    Menu(region.title) {
                        ForEach(Muscle.allCases.filter { $0.region == region }) { muscle in
                            Button(muscle.name) { selected = muscle }
                        }
                    }
                }
            } label: {
                Label(selected?.name ?? "Choose a muscle, or tap the body", systemImage: "list.bullet")
            }
        }
    }

    private func detail(_ muscle: Muscle) -> String {
        switch mode {
        case .week:
            return "\((weeklySets[muscle] ?? 0).trimmedText) sets this week (supporting work counts half)"
        case .workout:
            let names = (choice?.exercises ?? [])
                .filter { $0.primaryMuscles.contains(muscle) || $0.secondaryMuscles.contains(muscle) }
                .map(\.name)
            return names.isEmpty ? "Not trained by this workout" : names.joined(separator: ", ")
        case .muscle:
            let names = store.library.exercises.filter { $0.primaryMuscles.contains(muscle) }.map(\.name)
            return names.isEmpty ? "No exercise here targets it directly" : "Trained by: \(names.joined(separator: ", "))"
        }
    }
}
