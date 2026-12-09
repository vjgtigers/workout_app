import SwiftUI
import WorkoutCore

/// Confirms duration and saves one log for the whole stack.
struct FinishSheet: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    /// Receives the saved workout, for the recap.
    let onSaved: (WorkoutLog) -> Void
    @State private var minutes: Double?
    @State private var routineName = ""
    @State private var alsoSaveRoutine = false

    var body: some View {
        NavigationStack {
            Form {
                if let session = store.session {
                    Section("What will be saved") {
                        ForEach(session.blocks) { block in
                            HStack {
                                Text(block.name)
                                Spacer()
                                Text(block.hasResult ? "\(block.completedSets) sets done" : "Skipped")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section("Duration in minutes") {
                    NumberField(placeholder: "Optional", value: minutes, allowsDecimal: false) { minutes = $0 }
                }
                Section {
                    Toggle("Also save this stack as a workout", isOn: $alsoSaveRoutine)
                    if alsoSaveRoutine {
                        TextField("Workout name", text: $routineName)
                    }
                }
            }
            .navigationTitle("Finish workout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                }
            }
            .keyboardDoneBar()
            .onAppear {
                minutes = store.elapsedMinutes.map(Double.init)
                routineName = store.session?.title ?? ""
            }
        }
        .storeErrorAlert()
    }

    private func save() {
        do {
            if alsoSaveRoutine {
                try store.saveRoutine(name: routineName, blocks: store.currentStack())
            }
            let log = try store.finishSession(durationMinutes: minutes.map { Int($0) }.flatMap { $0 > 0 ? $0 : nil })
            dismiss()
            onSaved(log)
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }
}

/// Adds more blocks to the running workout without touching what is already entered.
struct BlockPickerSheet: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                let present = Set(store.session?.blocks.map(\.blockID) ?? [])
                ForEach(Program.allCases) { program in
                    let blocks = store.library.blocks(in: program)
                    if !blocks.isEmpty {
                        Section(program.title) {
                            ForEach(blocks) { block in
                                Button {
                                    store.addBlocks([RoutineBlock(blockID: block.id)])
                                    dismiss()
                                } label: {
                                    BlockRow(block: block)
                                }
                                .disabled(present.contains(block.id))
                            }
                        }
                    }
                }
            }
            .navigationTitle("Add a block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
