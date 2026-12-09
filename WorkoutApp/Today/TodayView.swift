import SwiftUI
import WorkoutCore

struct TodayView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(AppRouter.self) private var router

    var body: some View {
        NavigationStack {
            List {
                SuggestionSection()
                savedWorkouts
                weekSummary
                upcoming
                todoSummary
            }
            .navigationTitle("Today")
            .activeWorkoutBar()
        }
    }

    private var savedWorkouts: some View {
        Section("Saved workouts") {
            ForEach(store.data.routines) { routine in
                HStack {
                    VStack(alignment: .leading) {
                        Text(routine.name)
                        Text(routine.blocks.compactMap { store.library.block($0.blockID)?.shortName }
                            .joined(separator: " + "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Start") { router.start(StartRequest(routine: routine), in: store) }
                        .buttonStyle(.bordered)
                }
            }
            NavigationLink {
                WorkoutBuilderView()
            } label: {
                Label("Stack your own", systemImage: "square.stack.3d.up.fill")
            }
        }
    }

    private var weekSummary: some View {
        Section("This week") {
            ForEach([Program.upperBody, .forearm]) { program in
                let library = store.library
                let phase = Training.phase(for: program, on: store.today, data: store.data, library: library)
                let done = Training.weeklySets(for: program, containing: store.today, logs: store.data.logs, library: library)
                LabeledContent {
                    Text("\(done) of \(Training.weeklyTarget(for: program, phase: phase, library: library)) sets")
                } label: {
                    Text(program.title)
                    Text(phase.title)
                }
            }
        }
    }

    @ViewBuilder
    private var upcoming: some View {
        let entries = Planning.upcoming(data: store.data, from: store.today, count: 3).prefix(3)
        if !entries.isEmpty {
            Section("Coming up") {
                ForEach(Array(entries)) { entry in
                    LabeledContent(entry.title) {
                        if Planning.isCompleted(entry, logs: store.data.logs) {
                            Label("Done", systemImage: "checkmark")
                        } else {
                            Text(entry.day.relativeText(to: store.today))
                        }
                    }
                }
            }
        }
    }

    private var todoSummary: some View {
        let todos = store.todos(on: store.today)
        let open = todos.filter { !$0.isDone }
        return Section("To-do") {
            NavigationLink {
                TodoView()
            } label: {
                LabeledContent("Today's list") {
                    Text(todos.isEmpty ? "Nothing planned" : "\(open.count) of \(todos.count) left")
                }
            }
        }
    }
}

/// The next workout, with each block optional so forearms can be dropped or kept in one tap.
private struct SuggestionSection: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(AppRouter.self) private var router
    @State private var skipped: Set<String> = []

    var body: some View {
        let suggestion = store.suggestion
        let chosen = suggestion.blocks.filter { !skipped.contains($0.blockID) }
        Section {
            VStack(alignment: .leading, spacing: 4) {
                Text(suggestion.title).font(.title2.bold())
                Text(suggestion.reason).font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(suggestion.blocks) { entry in
                if let block = store.library.block(entry.blockID) {
                    Toggle(isOn: Binding(
                        get: { !skipped.contains(block.id) },
                        set: { include in
                            if include {
                                skipped.remove(block.id)
                            } else {
                                skipped.insert(block.id)
                            }
                        }
                    )) {
                        BlockRow(block: block)
                    }
                }
            }
            ForEach(suggestion.recoveries, id: \.program) { recovery in
                Label {
                    Text("\(recovery.program.title) trained \(recovery.lastDay.relativeText(to: store.today).lowercased()). Recovered \(recovery.readyAt.formatted(.dateTime.weekday(.abbreviated).hour().minute())).")
                } icon: {
                    Image(systemName: "bed.double")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            Button {
                let isWholeSuggestion = chosen.count == suggestion.blocks.count
                router.start(
                    StartRequest(
                        blocks: chosen,
                        routineID: isWholeSuggestion ? suggestion.routineID : nil,
                        scheduledID: suggestion.scheduledID,
                        name: isWholeSuggestion && suggestion.routineID != nil ? suggestion.title : nil
                    ),
                    in: store
                )
                skipped = []
            } label: {
                Text("Start workout").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(chosen.isEmpty)
        } header: {
            Text("Up next")
        }
        // A block skipped once must not stay skipped when the same suggestion comes round again.
        .onChange(of: suggestion.title) { skipped = [] }
    }
}
