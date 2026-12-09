import SwiftUI
import WorkoutCore

struct ScheduleView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(AppRouter.self) private var router
    @State private var isPlanning = false

    private var schedule: TrainingSchedule { store.data.schedule }

    private func update(_ change: (inout TrainingSchedule) -> Void) {
        var next = schedule
        change(&next)
        store.setSchedule(next)
    }

    var body: some View {
        List {
            rotationSettings
            if schedule.startDay != nil {
                weekdayPicker
                rotationOrder
            }
            upcoming
        }
        .navigationTitle("Schedule")
        .toolbar {
            EditButton()
            Button("Plan a date", systemImage: "calendar.badge.plus") { isPlanning = true }
                .disabled(store.data.routines.isEmpty)
        }
        .sheet(isPresented: $isPlanning) {
            PlanDateForm()
                .environment(store)
        }
    }

    private var rotationSettings: some View {
        Section {
            Toggle("Repeat a rotation", isOn: Binding(
                get: { schedule.startDay != nil },
                set: { isOn in update { $0.startDay = isOn ? store.today : nil } }
            ))
            if let start = schedule.startDay {
                DatePicker(
                    "Start on or after",
                    selection: Binding(get: { start.date() }, set: { date in update { $0.startDay = Day(date) } }),
                    displayedComponents: .date
                )
            }
        } footer: {
            Text("Saved workouts take turns on your training days.")
        }
    }

    private var weekdayPicker: some View {
        Section("Training days") {
            HStack {
                ForEach(1...7, id: \.self) { weekday in
                    let isOn = schedule.weekdays.contains(weekday)
                    Button(Calendar.current.veryShortWeekdaySymbols[weekday - 1]) {
                        update {
                            if isOn {
                                $0.weekdays.removeAll { $0 == weekday }
                            } else {
                                $0.weekdays = ($0.weekdays + [weekday]).sorted()
                            }
                        }
                    }
                    .buttonStyle(.bordered)
                    .tint(isOn ? Color.accentColor : Color.secondary)
                    .accessibilityLabel(Calendar.current.weekdaySymbols[weekday - 1])
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        }
    }

    private var rotationOrder: some View {
        Section("Rotation order") {
            ForEach(schedule.rotation, id: \.self) { id in
                Text(store.data.routines.first { $0.id == id }?.name ?? "Removed workout")
            }
            .onMove { source, destination in
                update { $0.rotation.move(fromOffsets: source, toOffset: destination) }
            }
            .onDelete { offsets in
                update { $0.rotation.remove(atOffsets: offsets) }
            }
            Menu("Add a saved workout") {
                ForEach(store.data.routines.filter { !schedule.rotation.contains($0.id) }) { routine in
                    Button(routine.name) { update { $0.rotation.append(routine.id) } }
                }
            }
        }
    }

    private var upcoming: some View {
        let entries = Planning.upcoming(data: store.data, from: store.today)
        return Section("Upcoming") {
            if entries.isEmpty {
                Text("No workouts scheduled.").foregroundStyle(.secondary)
            }
            ForEach(entries) { entry in
                HStack {
                    VStack(alignment: .leading) {
                        Text(entry.title)
                        Text(entry.day.relativeText(to: store.today))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if !entry.notes.isEmpty {
                            Text(entry.notes).font(.caption)
                        }
                    }
                    Spacer()
                    if Planning.isCompleted(entry, logs: store.data.logs) {
                        Label("Done", systemImage: "checkmark")
                    } else if let routine = store.data.routines.first(where: { $0.id == entry.routineID }) {
                        Button("Start") {
                            router.start(StartRequest(routine: routine, scheduledID: entry.id), in: store)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .swipeActions {
                    if let plannedID = entry.plannedID {
                        Button("Remove", role: .destructive) { store.deletePlannedWorkout(plannedID) }
                    }
                }
            }
        }
    }
}

private struct PlanDateForm: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var day: Day?
    @State private var routineID: UUID?
    @State private var notes = ""

    var body: some View {
        NavigationStack {
            Form {
                DatePicker(
                    "Date",
                    selection: Binding(get: { (day ?? store.today).date() }, set: { day = Day($0) }),
                    displayedComponents: .date
                )
                Picker("Workout", selection: Binding(
                    get: { routineID ?? store.data.routines.first?.id },
                    set: { routineID = $0 }
                )) {
                    ForEach(store.data.routines) { Text($0.name).tag(UUID?.some($0.id)) }
                }
                TextField("Notes", text: $notes, axis: .vertical)
            }
            .navigationTitle("Plan a date")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { add() }
                }
            }
        }
    }

    private func add() {
        let id = routineID ?? store.data.routines.first?.id
        guard let routine = store.data.routines.first(where: { $0.id == id }) else { return }
        store.addPlannedWorkout(PlannedWorkout(
            day: day ?? store.today, title: routine.name, routineID: routine.id, notes: notes
        ))
        dismiss()
    }
}
