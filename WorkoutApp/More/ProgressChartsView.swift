import Charts
import SwiftUI
import WorkoutCore

struct ProgressChartsView: View {
    @Environment(WorkoutStore.self) private var store
    @State private var selectedID: String?

    /// Exercises that appear in history, by name.
    private var logged: [(id: String, name: String)] {
        var names: [String: String] = [:]
        for exercise in store.data.logs.flatMap(\.exercises) where names[exercise.exerciseID] == nil {
            names[exercise.exerciseID] = store.library.exercise(exercise.exerciseID)?.name ?? exercise.name
        }
        return names.map { (id: $0.key, name: $0.value) }.sorted { $0.name < $1.name }
    }

    var body: some View {
        let options = logged
        List {
            if let id = selectedID ?? options.first?.id {
                Picker("Exercise", selection: Binding(get: { id }, set: { selectedID = $0 })) {
                    ForEach(options, id: \.id) { Text($0.name).tag($0.id) }
                }
                detail(for: id)
            } else {
                Text("Log a workout to see progress here.").foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Progress")
    }

    private func bestSetText(_ set: BestSet, unit: WeightUnit) -> String {
        set.weight > 0 ? "\(set.weight.trimmedText) \(unit.rawValue) × \(set.reps)" : "\(set.reps) reps"
    }

    @ViewBuilder
    private func detail(for exerciseID: String) -> some View {
        let unit = store.data.settings.weightUnit
        let isTimed = store.library.exercise(exerciseID)?.isTimed ?? false
        let points = Training.progress(of: exerciseID, in: store.data.logs, unit: unit)
        let valueLabel = isTimed ? "Longest hold (sec)" : "Top weight (\(unit.rawValue))"

        Section(valueLabel) {
            Chart(points) { point in
                LineMark(x: .value("Date", point.day.date()), y: .value(valueLabel, point.topValue))
                PointMark(x: .value("Date", point.day.date()), y: .value(valueLabel, point.topValue))
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .frame(height: 220)
        }
        Section {
            LabeledContent("Sessions logged", value: "\(points.count)")
            if isTimed {
                if let best = points.map(\.topValue).max() {
                    LabeledContent("Longest hold", value: "\(best.trimmedText) sec")
                }
            } else if let best = Training.bestSet(in: points) {
                // The set with the highest weight times reps, not just the heaviest weight.
                LabeledContent {
                    Text(bestSetText(best.set, unit: unit))
                } label: {
                    Text("Best set")
                    Text(best.day.shortText)
                }
            }
            if let reps = points.map(\.totalReps).max() {
                LabeledContent(isTimed ? "Most seconds in a session" : "Most reps in a session", value: "\(reps)")
            }
        }
    }
}
