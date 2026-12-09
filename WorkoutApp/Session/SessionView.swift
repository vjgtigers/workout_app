import SwiftUI
import WorkoutCore

/// One screen for the whole stack: every block, one rest timer, one Save.
struct SessionView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

    @State private var isAddingBlocks = false
    @State private var isFinishing = false
    @State private var isSavingRoutine = false
    @State private var isConfirmingDiscard = false
    @State private var isShowingMuscles = false
    @State private var routineName = ""
    /// Set by Save. The recap then replaces the workout until Done is tapped.
    @State private var finishedLog: WorkoutLog?

    var body: some View {
        NavigationStack {
            Group {
                if let finishedLog {
                    WorkoutRecapView(log: finishedLog, isJustFinished: true) { closeRecap() }
                        .toolbar(.hidden, for: .navigationBar)
                } else if let session = store.session {
                    content(session)
                } else {
                    ContentUnavailableView("No workout in progress", systemImage: "figure.cooldown")
                }
            }
            .navigationTitle(store.session?.title ?? "Workout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarItems }
            .sheet(isPresented: $isAddingBlocks) {
                BlockPickerSheet()
                    .environment(store)
            }
            .sheet(isPresented: $isShowingMuscles) {
                MuscleSheet(title: store.session?.title ?? "Workout", exercises: sessionExercises)
            }
            .sheet(isPresented: $isFinishing) {
                FinishSheet { log in
                    finishedLog = log
                }
                    .environment(store)
            }
            .alert("Save as workout", isPresented: $isSavingRoutine) {
                TextField("Name", text: $routineName)
                Button("Save") { saveRoutine() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Saves this stack of blocks and exercises so you can repeat it.")
            }
            .confirmationDialog("Discard this workout?", isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
                Button("Discard workout", role: .destructive) {
                    store.discardSession()
                    dismiss()
                }
            } message: {
                Text("Sets entered here will be deleted.")
            }
        }
        .storeErrorAlert()
    }

    private func content(_ session: ActiveSession) -> some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                if session.blocks.count > 1 {
                    BlockJumpBar(blocks: session.blocks) { blockID in
                        dismissKeyboard()
                        withAnimation { proxy.scrollTo(blockID, anchor: .top) }
                    }
                }
                ScrollView {
                    LazyVStack(spacing: 12, pinnedViews: [.sectionHeaders]) {
                        ForEach(session.blocks) { block in
                            Section {
                                ForEach(block.exercises) { exercise in
                                    ExerciseCard(block: block, exercise: exercise, unit: session.unit)
                                }
                            } header: {
                                BlockHeader(block: block, isFirst: block.id == session.blocks.first?.id,
                                            isLast: block.id == session.blocks.last?.id)
                            }
                            .id(block.id)
                        }
                        footer(session)
                    }
                    .padding(.horizontal)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .safeAreaInset(edge: .bottom) { RestTimerBar() }
        // After the rest timer, so Done sits between it and the keyboard.
        .keyboardDoneBar()
        .background(Color(.systemGroupedBackground))
    }

    private func footer(_ session: ActiveSession) -> some View {
        VStack(spacing: 12) {
            Button {
                isAddingBlocks = true
            } label: {
                Label("Add a block", systemImage: "plus.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)

            DatePicker(
                "Date",
                selection: Binding(get: { session.day.date() }, set: { store.setSessionDay(Day($0)) }),
                displayedComponents: .date
            )
            TextField(
                "Notes: elbow feel, energy, form…",
                text: Binding(get: { session.notes }, set: { store.setSessionNotes($0) }),
                axis: .vertical
            )
            .textFieldStyle(.roundedBorder)

            Button {
                isFinishing = true
            } label: {
                Text("Finish workout").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!session.hasResult)
        }
        .padding(.vertical)
    }

    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Minimize", systemImage: "chevron.down") { dismiss() }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu("Options", systemImage: "ellipsis.circle") {
                Button("Add a block", systemImage: "plus") { isAddingBlocks = true }
                Button("Muscles worked", systemImage: "figure.arms.open") { isShowingMuscles = true }
                Button("Save as workout", systemImage: "square.and.arrow.down") {
                    routineName = store.session?.title ?? ""
                    isSavingRoutine = true
                }
                .disabled(store.session?.blocks.isEmpty ?? true)
                Button("Discard workout", systemImage: "trash", role: .destructive) {
                    isConfirmingDiscard = true
                }
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("Finish") { isFinishing = true }
                .disabled(!(store.session?.hasResult ?? false))
        }
    }

    private var sessionExercises: [Exercise] {
        let library = store.library
        return (store.session?.blocks ?? []).flatMap(\.exercises).map { library.exerciseOrPlaceholder($0.exerciseID) }
    }

    private func saveRoutine() {
        do {
            try store.saveRoutine(name: routineName, blocks: store.currentStack())
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }

    /// Done on the recap: back to the Today tab, where the next workout starts.
    private func closeRecap() {
        router.tab = .today
        router.finishedWorkouts += 1
        dismiss()
    }
}

/// Jumps between blocks, for example from an upper-body block to forearms and back.
private struct BlockJumpBar: View {
    let blocks: [SessionBlock]
    let select: (UUID) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(blocks) { block in
                    Button {
                        select(block.id)
                    } label: {
                        HStack(spacing: 6) {
                            if block.completedSets == block.totalSets && block.totalSets > 0 {
                                Image(systemName: "checkmark.circle.fill")
                            }
                            Text(block.shortName)
                            Text("\(block.completedSets)/\(block.totalSets)").foregroundStyle(.secondary)
                        }
                        .font(.subheadline)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
        .background(.bar)
    }
}

private struct BlockHeader: View {
    @Environment(WorkoutStore.self) private var store

    let block: SessionBlock
    let isFirst: Bool
    let isLast: Bool
    @State private var isAddingExercise = false

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(block.name).font(.title3.bold())
                if block.program != .custom {
                    Text("\(block.phase.title) · aim for \(Training.targetRIR(for: block.program, phase: block.phase)) reps in reserve")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Menu {
                Button("Add exercise", systemImage: "plus") { isAddingExercise = true }
                Button("Move up", systemImage: "arrow.up") { store.moveBlock(block.id, by: -1) }
                    .disabled(isFirst)
                Button("Move down", systemImage: "arrow.down") { store.moveBlock(block.id, by: 1) }
                    .disabled(isLast)
                Button("Remove block", systemImage: "trash", role: .destructive) {
                    store.removeBlock(block.id)
                }
            } label: {
                Image(systemName: "ellipsis")
                    .padding(10)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Options for \(block.name)")
        }
        .padding(.vertical, 8)
        .background(Color(.systemGroupedBackground))
        .sheet(isPresented: $isAddingExercise) {
            ExercisePickerSheet { exercise in
                store.addExercise(exercise.id, toBlock: block.id)
            }
            .environment(store)
        }
    }
}
