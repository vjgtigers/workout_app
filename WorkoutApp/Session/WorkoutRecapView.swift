import SwiftUI
import WorkoutCore

/// What a saved workout added up to, with one large Done button at the bottom.
/// Shown in place of the workout right after Save, and from a workout in History.
struct WorkoutRecapView: View {
    @Environment(WorkoutStore.self) private var store

    let log: WorkoutLog
    /// Right after Save the screen says the workout is complete; from History it is just the recap.
    var isJustFinished = false
    let onDone: () -> Void
    @State private var selected: Muscle?

    var body: some View {
        let recap = WorkoutRecap(log: log, history: store.data.logs)
        let library = store.library
        let exercises = log.exercises.compactMap { library.exercise($0.exerciseID) }
        let load = MuscleLoad.highlight(exercises)

        VStack(spacing: 12) {
            VStack(spacing: 12) {
                header
                stats(recap)
                if let previousDay = recap.previousDay {
                    comparison(recap.changes, since: previousDay)
                }
            }
            .padding(.horizontal)

            if load.isEmpty {
                Spacer()
            } else {
                BodyExplorerView(highlight: load, selected: $selected) { muscle in
                    exercises
                        .filter { $0.primaryMuscles.contains(muscle) || $0.secondaryMuscles.contains(muscle) }
                        .map(\.name)
                        .joined(separator: ", ")
                }
            }
        }
        .padding(.top)
        .safeAreaInset(edge: .bottom) { doneButton }
        .background(Color(.systemGroupedBackground))
    }

    private var header: some View {
        VStack(spacing: 4) {
            if isJustFinished {
                Label("Workout complete", systemImage: "checkmark.seal.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.green)
            }
            Text(log.name)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
                .lineLimit(2)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        var parts = [log.day.shortText]
        if let minutes = log.durationMinutes { parts.append(minutesText(minutes)) }
        return parts.joined(separator: " · ")
    }

    private func stats(_ recap: WorkoutRecap) -> some View {
        HStack(spacing: 10) {
            StatTile(value: "\(recap.exerciseCount)", label: recap.exerciseCount == 1 ? "Exercise" : "Exercises")
            StatTile(value: "\(recap.setCount)", label: recap.setCount == 1 ? "Set" : "Sets")
            // Bodyweight and timed workouts have no volume, so they show reps instead, or nothing.
            if recap.volume > 0 {
                StatTile(value: "\(Int(recap.volume.rounded()).formatted()) \(log.unit.rawValue)", label: "Volume")
            } else if recap.reps > 0 {
                StatTile(value: recap.reps.formatted(), label: "Reps")
            }
        }
    }

    private func comparison(_ changes: [RecapChange], since day: Day) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Compared with \(day.shortText)")
                .font(.caption)
                .foregroundStyle(.secondary)
            // Side by side when they fit, otherwise one under the other.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { changeLabels(changes) }
                VStack(alignment: .leading, spacing: 4) { changeLabels(changes) }
            }
            .font(.subheadline.weight(.medium))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }

    private func changeLabels(_ changes: [RecapChange]) -> some View {
        ForEach(changes, id: \.self) { change in
            Label {
                Text(change.text)
            } icon: {
                Image(systemName: Self.symbol(for: change.direction))
                    .foregroundStyle(Self.color(for: change.direction))
            }
        }
    }

    private static func symbol(for direction: RecapChange.Direction) -> String {
        switch direction {
        case .up: return "arrow.up.circle.fill"
        case .down: return "arrow.down.circle.fill"
        case .same: return "equal.circle.fill"
        }
    }

    /// Less than last time is not a failure, such as on a lighter day, so it is orange rather than red.
    private static func color(for direction: RecapChange.Direction) -> Color {
        switch direction {
        case .up: return .green
        case .down: return .orange
        case .same: return .secondary
        }
    }

    /// Full width and tall enough to hit without looking, above the home indicator.
    private var doneButton: some View {
        Button(action: onDone) {
            Text("Done")
                .font(.title3.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 52)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: 14))
        .keyboardShortcut(.defaultAction)
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }
}

/// One number on the recap, such as "18 Sets".
private struct StatTile: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title3.bold())
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }
}
