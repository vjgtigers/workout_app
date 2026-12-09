import SwiftUI
import WorkoutCore

/// Creates or edits a custom block.
struct BlockEditorView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let blockID: String
    private let isNew: Bool
    @State private var name: String
    @State private var focus: String
    @State private var items: [Prescription]
    @State private var isPickingExercise = false

    init(block: WorkoutBlock? = nil) {
        isNew = block == nil
        blockID = block?.id ?? "custom-\(UUID().uuidString)"
        _name = State(initialValue: block?.name ?? "")
        _focus = State(initialValue: block?.focus ?? "")
        _items = State(initialValue: block?.items ?? [])
    }

    var body: some View {
        Form {
            Section {
                TextField("Block name", text: $name)
                TextField("Focus (optional)", text: $focus)
            }
            ForEach($items) { $item in
                Section(store.library.exerciseOrPlaceholder(item.exerciseID).name) {
                    Stepper("Sets: \(item.sets)", value: $item.sets, in: 1...10)
                    Stepper("Lowest reps: \(item.repMin)", value: $item.repMin, in: 1...item.repMax)
                    Stepper("Highest reps: \(item.repMax)", value: $item.repMax, in: item.repMin...max(item.repMin, 120))
                    Stepper("Rest: \(item.restSeconds)s", value: $item.restSeconds, in: 15...600, step: 15)
                    Button("Remove", role: .destructive) {
                        items.removeAll { $0.exerciseID == item.exerciseID }
                    }
                }
            }
            Section {
                Button("Add exercise", systemImage: "plus") { isPickingExercise = true }
            }
        }
        .navigationTitle(isNew ? "New block" : "Edit block")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Save") { save() }
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || items.isEmpty)
        }
        .sheet(isPresented: $isPickingExercise) {
            ExercisePickerSheet { exercise in
                guard !items.contains(where: { $0.exerciseID == exercise.id }) else { return }
                items.append(Prescription(exerciseID: exercise.id, sets: 3, repMin: 8, repMax: 12, restSeconds: 90))
            }
            .environment(store)
        }
    }

    private func save() {
        // Rebuilding each prescription keeps ramp-up sets in step with the edited set count.
        let cleaned = items.map {
            Prescription(
                exerciseID: $0.exerciseID, sets: $0.sets, repMin: $0.repMin, repMax: $0.repMax,
                restSeconds: $0.restSeconds
            )
        }
        do {
            try store.saveCustomBlock(WorkoutBlock(id: blockID, name: name, focus: focus, items: cleaned))
            dismiss()
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }
}

struct ExercisePickerSheet: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let onPick: (Exercise) -> Void
    @State private var search = ""

    private var matches: [Exercise] {
        let all = store.library.exercises.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return search.isEmpty ? all : all.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        ExerciseEditorView { exercise in
                            onPick(exercise)
                            dismiss()
                        }
                    } label: {
                        Label("Create a new exercise", systemImage: "plus")
                    }
                }
                Section {
                    ForEach(matches) { exercise in
                        Button(exercise.name) {
                            onPick(exercise)
                            dismiss()
                        }
                        .foregroundStyle(.primary)
                    }
                }
            }
            .searchable(text: $search)
            .navigationTitle("Exercises")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

private struct ExerciseEditorView: View {
    @Environment(WorkoutStore.self) private var store

    let onSaved: (Exercise) -> Void
    @State private var name = ""
    @State private var cue = ""
    @State private var isTimed = false
    @State private var isPerSide = false
    @State private var primary: Set<Muscle> = []
    @State private var secondary: Set<Muscle> = []

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $name)
                TextField("Form cue (optional)", text: $cue, axis: .vertical)
                Toggle("Timed hold", isOn: $isTimed)
                Toggle("Each side separately", isOn: $isPerSide)
            }
            Section("Muscles (used for 3D highlighting)") {
                NavigationLink("Main muscles: \(primary.count)") {
                    MuscleChecklist(title: "Main muscles", selection: $primary)
                }
                NavigationLink("Supporting muscles: \(secondary.count)") {
                    MuscleChecklist(title: "Supporting muscles", selection: $secondary)
                }
            }
        }
        .navigationTitle("New exercise")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Save") { save() }
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    private func save() {
        let exercise = Exercise(
            id: "custom-\(UUID().uuidString)", name: name.trimmingCharacters(in: .whitespaces),
            isTimed: isTimed, isPerSide: isPerSide, cue: cue,
            primaryMuscles: Muscle.allCases.filter { primary.contains($0) },
            secondaryMuscles: Muscle.allCases.filter { secondary.contains($0) && !primary.contains($0) }
        )
        do {
            try store.saveCustomExercise(exercise)
            onSaved(exercise)
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }
}

private struct MuscleChecklist: View {
    let title: String
    @Binding var selection: Set<Muscle>

    var body: some View {
        List {
            ForEach(BodyRegion.allCases) { region in
                Section(region.title) {
                    ForEach(Muscle.allCases.filter { $0.region == region }) { muscle in
                        Button {
                            if selection.contains(muscle) {
                                selection.remove(muscle)
                            } else {
                                selection.insert(muscle)
                            }
                        } label: {
                            HStack {
                                Text(muscle.name)
                                Spacer()
                                if selection.contains(muscle) {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                }
            }
        }
        .navigationTitle(title)
    }
}
