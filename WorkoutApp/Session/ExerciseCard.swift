import SwiftUI
import WorkoutCore

struct ExerciseCard: View {
    @Environment(WorkoutStore.self) private var store

    let block: SessionBlock
    let exercise: SessionExercise
    let unit: WeightUnit
    @State private var isShowingMuscles = false

    private var definition: Exercise { store.library.exerciseOrPlaceholder(exercise.exerciseID) }
    private var prescription: Prescription { exercise.prescription }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            if !definition.cue.isEmpty || !definition.steps.isEmpty {
                formGuide
            }
            columnTitles
            ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { index, set in
                SetRow(number: index + 1, set: set, exerciseID: exercise.id,
                       isTimed: definition.isTimed,
                       repPlaceholder: "\(prescription.repMin)",
                       rirPlaceholder: Training.targetRIR(for: block.program, phase: block.phase))
            }
            HStack {
                Button("Add set", systemImage: "plus") { store.addSet(to: exercise.id) }
                Button("Remove set", systemImage: "minus") { store.removeLastSet(from: exercise.id) }
                    .disabled(exercise.sets.count <= 1)
                Spacer()
                Button("Rest \(prescription.restSeconds)s", systemImage: "timer") {
                    store.startRest(seconds: prescription.restSeconds, label: definition.name)
                }
            }
            .font(.footnote)
            .buttonStyle(.bordered)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .sheet(isPresented: $isShowingMuscles) {
            MuscleSheet(title: definition.name, exercises: [definition])
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top) {
                Text(definition.name).font(.headline)
                if prescription.isOptional {
                    Text("Optional").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Muscles worked", systemImage: "figure.arms.open") { isShowingMuscles = true }
                    .labelStyle(.iconOnly)
                Menu {
                    if let link = definition.guideURL.flatMap(URL.init(string:)) {
                        Link("How to do it", destination: link)
                    }
                    Button("Remove exercise", systemImage: "trash", role: .destructive) {
                        store.removeExercise(exercise.id)
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .padding(.horizontal, 6)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Options for \(definition.name)")
            }
            Text(Training.targetLabel(prescription, exercise: definition, phase: block.phase))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let last = Training.lastPerformance(of: exercise.exerciseID, in: store.data.logs) {
                Text("Last (\(last.day.shortText)): \(setSummary(last.sets, unit: last.unit, isTimed: definition.isTimed))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if Training.isReadyToProgress(prescription, exercise: definition, sets: exercise.sets, phase: block.phase) {
                Label("Ready to progress: \(definition.incrementHint)", systemImage: "arrow.up.right.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.green)
            }
        }
    }

    private var formGuide: some View {
        DisclosureGroup("Form guide") {
            VStack(alignment: .leading, spacing: 6) {
                if !definition.cue.isEmpty {
                    Text(definition.cue)
                }
                ForEach(Array(definition.steps.enumerated()), id: \.offset) { index, step in
                    Text("\(index + 1). \(step)")
                }
            }
            .font(.footnote)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.footnote)
    }

    private var columnTitles: some View {
        HStack {
            Text("Set").frame(width: 30, alignment: .leading)
            Text(unit.rawValue).frame(maxWidth: .infinity)
            Text((definition.isTimed ? "Sec" : "Reps") + (definition.isPerSide ? "/side" : ""))
                .frame(maxWidth: .infinity)
            Text("RIR").frame(maxWidth: .infinity)
            Text("Done").frame(width: 44)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}

private struct SetRow: View {
    @Environment(WorkoutStore.self) private var store

    let number: Int
    let set: SetEntry
    let exerciseID: UUID
    let isTimed: Bool
    let repPlaceholder: String
    let rirPlaceholder: String

    var body: some View {
        HStack {
            Text("\(number)").frame(width: 30, alignment: .leading)
            NumberField(placeholder: "0", value: set.weight) { weight in
                store.updateSet(set.id, in: exerciseID) { $0.weight = weight }
            }
            .accessibilityLabel("Set \(number) weight")
            NumberField(placeholder: repPlaceholder, value: set.reps.map(Double.init), allowsDecimal: false) { reps in
                store.updateSet(set.id, in: exerciseID) { $0.reps = reps.map { Int($0) } }
            }
            .accessibilityLabel("Set \(number) \(isTimed ? "seconds" : "reps")")
            NumberField(placeholder: rirPlaceholder, value: set.rir) { rir in
                store.updateSet(set.id, in: exerciseID) { $0.rir = rir }
            }
            .accessibilityLabel("Set \(number) reps in reserve")
            Button {
                dismissKeyboard()
                store.toggleDone(set.id, in: exerciseID)
            } label: {
                Image(systemName: set.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(set.isDone ? Color.green : Color.secondary)
                    .frame(width: 44, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // A tap you can feel when a set is ticked off, not when it is unticked.
            .sensoryFeedback(.impact(weight: .medium), trigger: set.isDone) { wasDone, isDone in !wasDone && isDone }
            .accessibilityLabel("Set \(number) done")
            .accessibilityAddTraits(set.isDone ? .isSelected : [])
        }
    }
}
