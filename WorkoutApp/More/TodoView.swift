import SwiftUI
import WorkoutCore

struct TodoView: View {
    @Environment(WorkoutStore.self) private var store
    @State private var selectedDay: Day?
    @State private var editing: TodoItem?

    private static let presets: [(label: String, text: String, category: TodoCategory, minutes: Int)] = [
        ("15m bedroom reset", "15-min bedroom reset (trash + laundry)", .cleaning, 15),
        ("20m forearm session", "Complete Forearm Session (Ramp-Up)", .workout, 20),
        ("5m 100-day log", "Fill in today's entry in DAILY_PRODUCTIVITY_LOG.txt", .productivity, 5)
    ]

    /// Iron Log opens on tomorrow, for planning the night before.
    private var day: Day { selectedDay ?? store.today.adding(days: 1) }

    var body: some View {
        let todos = store.todos(on: day)
        List {
            Section {
                Picker("Day", selection: Binding(get: { day }, set: { selectedDay = $0 })) {
                    Text("Today").tag(store.today)
                    Text("Tomorrow").tag(store.today.adding(days: 1))
                }
                .pickerStyle(.segmented)
                DatePicker(
                    "Date",
                    selection: Binding(get: { day.date() }, set: { selectedDay = Day($0) }),
                    displayedComponents: .date
                )
                timeSummary(todos)
            }

            Section(day.relativeText(to: store.today)) {
                if todos.isEmpty {
                    Text("Nothing queued. Add one or two small must-do wins.").foregroundStyle(.secondary)
                }
                ForEach(todos) { todo in
                    row(todo)
                }
            }

            Section("Quick add") {
                ForEach(Self.presets, id: \.label) { preset in
                    Button(preset.label, systemImage: "plus") {
                        save(TodoItem(day: day, text: preset.text, category: preset.category,
                                      estimatedMinutes: preset.minutes, createdAt: store.currentDate))
                    }
                }
                Button("Move unfinished to the next day", systemImage: "arrow.right.to.line") {
                    if store.carryOverTodos(from: day) > 0 {
                        selectedDay = day.adding(days: 1)
                    }
                }
                .disabled(todos.allSatisfy(\.isDone))
            }
        }
        .navigationTitle("To-do")
        .toolbar {
            Button("Add task", systemImage: "plus") {
                editing = TodoItem(day: day, text: "", createdAt: store.currentDate)
            }
        }
        .sheet(item: $editing) { todo in
            TodoForm(todo: todo)
                .environment(store)
        }
    }

    private func row(_ todo: TodoItem) -> some View {
        HStack {
            Button {
                var changed = todo
                changed.isDone.toggle()
                save(changed)
            } label: {
                Image(systemName: todo.isDone ? "checkmark.circle.fill" : "circle").font(.title3)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(todo.isDone ? "Mark not done" : "Mark done")

            Button {
                editing = todo
            } label: {
                VStack(alignment: .leading) {
                    Text(todo.text).strikethrough(todo.isDone)
                    Text(caption(todo)).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
        }
        .swipeActions {
            Button("Delete", role: .destructive) { store.deleteTodo(todo.id) }
            Button("Next day") {
                var changed = todo
                changed.day = todo.day.adding(days: 1)
                save(changed)
            }
        }
    }

    private func caption(_ todo: TodoItem) -> String {
        var parts = [todo.category.rawValue, todo.tier == .floor ? "Daily floor" : "Bonus"]
        if let minutes = todo.estimatedMinutes { parts.append(minutesText(minutes)) }
        return parts.joined(separator: " · ")
    }

    private func timeSummary(_ todos: [TodoItem]) -> some View {
        func total(_ items: [TodoItem]) -> String {
            minutesText(items.reduce(0) { $0 + ($1.estimatedMinutes ?? 0) })
        }
        let open = todos.filter { !$0.isDone }
        return VStack(alignment: .leading) {
            Text("Time remaining: \(total(open))")
            Text("Daily floor left: \(total(open.filter { $0.tier == .floor }))")
            Text("Total planned: \(total(todos))")
        }
        .font(.footnote)
    }

    private func save(_ todo: TodoItem) {
        do {
            try store.saveTodo(todo)
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }
}

private struct TodoForm: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State var todo: TodoItem

    var body: some View {
        NavigationStack {
            Form {
                TextField("Task", text: $todo.text, axis: .vertical)
                LabeledContent("Estimated minutes") {
                    NumberField(placeholder: "–", value: todo.estimatedMinutes.map(Double.init), allowsDecimal: false) {
                        todo.estimatedMinutes = $0.map { Int($0) }
                    }
                }
                DatePicker("Date", selection: $todo.day.asDate, displayedComponents: .date)
                Picker("Category", selection: $todo.category) {
                    ForEach(TodoCategory.allCases) { Text($0.rawValue).tag($0) }
                }
                Picker("Priority", selection: $todo.tier) {
                    ForEach(TodoTier.allCases) { Text($0.title).tag($0) }
                }
            }
            .navigationTitle("Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try store.saveTodo(todo)
                            dismiss()
                        } catch {
                            store.errorMessage = error.localizedDescription
                        }
                    }
                    .disabled(todo.text.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .keyboardDoneBar()
        }
        .storeErrorAlert()
    }
}
