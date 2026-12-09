import SwiftUI
import WorkoutCore

struct HistoryView: View {
    @Environment(WorkoutStore.self) private var store
    @State private var filter: Program?
    @State private var pendingDelete: WorkoutLog?

    private var logs: [WorkoutLog] {
        guard let filter else { return store.data.logs }
        let library = store.library
        return store.data.logs.filter { Training.includes($0, program: filter, library: library) }
    }

    var body: some View {
        NavigationStack {
            List {
                Picker("Show", selection: $filter) {
                    Text("All").tag(Program?.none)
                    ForEach(Program.allCases) { program in
                        Text(program.title).tag(Program?.some(program))
                    }
                }
                .pickerStyle(.segmented)

                if logs.isEmpty {
                    Text("No completed workouts match yet.").foregroundStyle(.secondary)
                }
                ForEach(logs) { log in
                    NavigationLink {
                        LogDetailView(logID: log.id)
                    } label: {
                        VStack(alignment: .leading) {
                            Text(log.name)
                            Text(subtitle(log)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions {
                        Button("Delete", role: .destructive) { pendingDelete = log }
                    }
                }
            }
            .navigationTitle("History")
            .activeWorkoutBar()
            .confirmationDialog(
                "Delete this workout?",
                isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                titleVisibility: .visible, presenting: pendingDelete
            ) { log in
                Button("Delete", role: .destructive) { store.deleteLog(log.id) }
            } message: { log in
                Text("\(log.name), \(log.day.shortText). This cannot be undone.")
            }
        }
    }

    private func subtitle(_ log: WorkoutLog) -> String {
        var parts = [log.day.shortText, "\(log.setCount) sets"]
        if let minutes = log.durationMinutes { parts.append(minutesText(minutes)) }
        return parts.joined(separator: " · ")
    }
}

struct LogDetailView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

    let logID: UUID
    @State private var draft: WorkoutLog?
    @State private var isConfirmingDelete = false
    @State private var isShowingRecap = false

    var body: some View {
        if let log = store.data.logs.first(where: { $0.id == logID }) {
            Group {
                if draft != nil {
                    LogEditor(log: Binding(get: { self.draft ?? log }, set: { self.draft = $0 })) {
                        isConfirmingDelete = true
                    }
                } else {
                    summary(log)
                }
            }
            .navigationTitle(log.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let draft {
                    Button("Cancel") { self.draft = nil }
                    Button("Save") {
                        store.updateLog(draft)
                        self.draft = nil
                    }
                } else {
                    Button("Edit") { draft = log }
                }
            }
            .confirmationDialog("Delete this workout?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    draft = nil
                    store.deleteLog(log.id)
                    dismiss()
                }
            } message: {
                Text("\(log.name), \(log.day.shortText). This cannot be undone.")
            }
        } else {
            ContentUnavailableView("Workout deleted", systemImage: "trash")
        }
    }

    private func summary(_ log: WorkoutLog) -> some View {
        List {
            Section {
                LabeledContent("Date", value: log.day.shortText)
                if let minutes = log.durationMinutes {
                    LabeledContent("Duration", value: minutesText(minutes))
                }
                if !log.notes.isEmpty {
                    Text(log.notes)
                }
            }
            Section("Exercises") {
                ForEach(log.exercises) { exercise in
                    VStack(alignment: .leading) {
                        Text(exercise.name)
                        Text(setSummary(exercise.sets, unit: log.unit, isTimed: exercise.isTimed))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section {
                Button("Show recap", systemImage: "chart.bar.fill") { isShowingRecap = true }
                if !repeatableBlocks(log).isEmpty {
                    Button("Repeat this workout", systemImage: "arrow.clockwise") {
                        repeatWorkout(log)
                    }
                }
            }
            MusclePreviewSection(exercises: log.exercises.compactMap { store.library.exercise($0.exerciseID) })
        }
        .sheet(isPresented: $isShowingRecap) {
            WorkoutRecapView(log: log) { isShowingRecap = false }
                .environment(store)
                // Dragging turns the body, so it must not also pull the sheet closed.
                .interactiveDismissDisabled()
        }
    }

    private func repeatableBlocks(_ log: WorkoutLog) -> [RoutineBlock] {
        log.blockIDs.filter { store.library.block($0) != nil }.map { RoutineBlock(blockID: $0) }
    }

    /// Uses the saved workout when it still matches, so custom exercise choices come back.
    private func repeatWorkout(_ log: WorkoutLog) {
        let saved = store.data.routines.first {
            $0.id == log.routineID && Set($0.blocks.map(\.blockID)) == Set(log.blockIDs)
        }
        if let saved {
            router.start(StartRequest(routine: saved), in: store)
        } else {
            router.start(StartRequest(blocks: repeatableBlocks(log)), in: store)
        }
    }
}

private struct LogEditor: View {
    @Binding var log: WorkoutLog
    /// Asks the screen to confirm and delete this workout.
    let onDelete: () -> Void

    var body: some View {
        Form {
            Section {
                DatePicker("Date", selection: $log.day.asDate, displayedComponents: .date)
                Picker("Weight unit", selection: $log.unit) {
                    ForEach(WeightUnit.allCases) { Text($0.rawValue).tag($0) }
                }
                LabeledContent("Minutes") {
                    NumberField(placeholder: "–", value: log.durationMinutes.map(Double.init), allowsDecimal: false) {
                        log.durationMinutes = $0.map { Int($0) }
                    }
                }
                TextField("Notes", text: $log.notes, axis: .vertical)
            }
            ForEach($log.exercises) { $exercise in
                Section(exercise.name) {
                    ForEach(exercise.sets.indices, id: \.self) { index in
                        HStack {
                            Text("\(index + 1)").frame(width: 24)
                            NumberField(placeholder: log.unit.rawValue, value: exercise.sets[index].weight) {
                                exercise.sets[index].weight = $0
                            }
                            NumberField(
                                placeholder: exercise.isTimed ? "sec" : "reps",
                                value: exercise.sets[index].reps.map(Double.init), allowsDecimal: false
                            ) {
                                exercise.sets[index].reps = $0.map { Int($0) }
                            }
                            NumberField(placeholder: "RIR", value: exercise.sets[index].rir) {
                                exercise.sets[index].rir = $0
                            }
                        }
                    }
                    HStack {
                        Button("Add set") {
                            exercise.sets.append(exercise.sets.last ?? LoggedSet())
                        }
                        Spacer()
                        Button("Remove set", role: .destructive) {
                            if !exercise.sets.isEmpty { exercise.sets.removeLast() }
                        }
                        .disabled(exercise.sets.count <= 1)
                    }
                    .buttonStyle(.borderless)
                }
            }
            Section {
                Button("Delete workout", role: .destructive, action: onDelete)
            }
        }
        .keyboardDoneBar()
    }
}
