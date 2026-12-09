import SwiftUI
import WorkoutCore

struct RoutineDetailView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

    let routineID: UUID
    @State private var isConfirmingDelete = false

    var body: some View {
        if let routine = store.data.routines.first(where: { $0.id == routineID }) {
            content(routine)
        } else {
            ContentUnavailableView("Workout removed", systemImage: "trash")
        }
    }

    private func content(_ routine: Routine) -> some View {
        let library = store.library
        let exercises = library.exercises(in: routine)
        return List {
            Section {
                Button("Start workout", systemImage: "play.fill") {
                    router.start(StartRequest(routine: routine), in: store)
                }
                if store.session != nil {
                    Button("Add to workout in progress", systemImage: "plus.square.on.square") {
                        router.addToWorkout(routine.blocks, in: store)
                    }
                }
            }
            ForEach(routine.blocks) { entry in
                if let block = library.block(entry.blockID) {
                    Section(block.name) {
                        PrescriptionList(items: entry.items ?? block.items, program: block.program)
                    }
                }
            }
            MusclePreviewSection(exercises: exercises)
            Section {
                NavigationLink("Edit blocks and name") {
                    WorkoutBuilderView(routine: routine)
                }
                Button("Delete saved workout", role: .destructive) { isConfirmingDelete = true }
            }
        }
        .navigationTitle(routine.name)
        .confirmationDialog("Delete \(routine.name)?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                store.deleteRoutine(routine.id)
                dismiss()
            }
        } message: {
            Text("History is kept. The workout is also removed from your schedule.")
        }
    }
}

struct BlockDetailView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

    let blockID: String
    @State private var isConfirmingDelete = false

    var body: some View {
        if let block = store.library.block(blockID) {
            content(block)
        } else {
            ContentUnavailableView("Block removed", systemImage: "trash")
        }
    }

    private func content(_ block: WorkoutBlock) -> some View {
        let isCustom = store.data.customBlocks.contains { $0.id == block.id }
        return List {
            Section {
                Button("Start with this block", systemImage: "play.fill") {
                    router.start(StartRequest(blocks: [RoutineBlock(blockID: block.id)]), in: store)
                }
                if store.session != nil {
                    Button("Add to workout in progress", systemImage: "plus.square.on.square") {
                        router.addToWorkout([RoutineBlock(blockID: block.id)], in: store)
                    }
                }
            }
            Section("Exercises") {
                PrescriptionList(items: block.items, program: block.program)
            }
            MusclePreviewSection(exercises: store.library.exercises(in: block))
            if isCustom {
                Section {
                    NavigationLink("Edit block") { BlockEditorView(block: block) }
                    Button("Delete block", role: .destructive) { isConfirmingDelete = true }
                }
            }
        }
        .navigationTitle(block.shortName)
        .confirmationDialog("Delete \(block.name)?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                store.deleteCustomBlock(block.id)
                dismiss()
            }
        } message: {
            Text("History is kept. The block is removed from saved workouts.")
        }
    }
}

private struct PrescriptionList: View {
    @Environment(WorkoutStore.self) private var store

    let items: [Prescription]
    let program: Program

    var body: some View {
        let phase = Training.phase(for: program, on: store.today, data: store.data, library: store.library)
        ForEach(items) { item in
            let exercise = store.library.exerciseOrPlaceholder(item.exerciseID)
            LabeledContent {
                Text(Training.targetLabel(item, exercise: exercise, phase: phase))
            } label: {
                Text(exercise.name)
                if item.isOptional { Text("Optional") }
            }
        }
    }
}

/// A button that opens the 3D body highlighting what these exercises work.
struct MusclePreviewSection: View {
    let exercises: [Exercise]
    @State private var isShowing = false

    var body: some View {
        Section("Muscles") {
            let load = MuscleLoad.highlight(exercises)
            Text(Muscle.allCases.filter { load[$0] == MuscleLoad.primary }.map(\.name).joined(separator: ", "))
                .font(.footnote)
            Button("Show on 3D body", systemImage: "figure.arms.open") { isShowing = true }
                .sheet(isPresented: $isShowing) {
                    MuscleSheet(title: "Muscles worked", exercises: exercises)
                }
        }
    }
}
