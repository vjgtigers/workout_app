import SwiftUI
import WorkoutCore

/// Stack any blocks, reorder them, then start the workout or save it for next time.
struct WorkoutBuilderView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

    private let routine: Routine?
    @State private var name: String
    @State private var stack: [RoutineBlock]

    init(routine: Routine? = nil) {
        self.routine = routine
        _name = State(initialValue: routine?.name ?? "")
        _stack = State(initialValue: routine?.blocks ?? [])
    }

    private var defaultName: String {
        stack.compactMap { store.library.block($0.blockID)?.shortName }.joined(separator: " + ")
    }

    var body: some View {
        List {
            Section {
                if stack.isEmpty {
                    Text("Tap blocks below to stack them.").foregroundStyle(.secondary)
                }
                ForEach(stack) { entry in
                    if let block = store.library.block(entry.blockID) {
                        BlockRow(block: block)
                    }
                }
                .onMove { stack.move(fromOffsets: $0, toOffset: $1) }
                .onDelete { stack.remove(atOffsets: $0) }
            } header: {
                Text("Your stack, in order")
            } footer: {
                Text("Drag to reorder. Swipe to remove.")
            }

            Section("Add blocks") {
                ForEach(store.library.blocks.filter { block in !stack.contains { $0.blockID == block.id } }) { block in
                    Button {
                        stack.append(RoutineBlock(blockID: block.id))
                    } label: {
                        HStack {
                            BlockRow(block: block)
                            Spacer()
                            Image(systemName: "plus.circle.fill")
                        }
                    }
                    .foregroundStyle(.primary)
                }
            }

            Section {
                TextField(defaultName.isEmpty ? "Workout name" : defaultName, text: $name)
                Button(routine == nil ? "Save workout" : "Save changes", systemImage: "square.and.arrow.down") {
                    save()
                }
                .disabled(stack.isEmpty)
                Button("Start now", systemImage: "play.fill") {
                    router.start(StartRequest(blocks: stack, name: name.isEmpty ? nil : name), in: store)
                }
                .disabled(stack.isEmpty)
            }

            if !stack.isEmpty {
                MusclePreviewSection(
                    exercises: store.library.exercises(in: Routine(name: name, blocks: stack))
                )
            }
        }
        .navigationTitle(routine == nil ? "Stack a workout" : "Edit workout")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
    }

    private func save() {
        do {
            try store.saveRoutine(
                id: routine?.id ?? UUID(), name: name.isEmpty ? defaultName : name, blocks: stack
            )
            dismiss()
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }
}
