import Foundation
import Observation

public enum StoreError: LocalizedError, Equatable {
    case nothingToSave
    case noActiveWorkout
    case missingName

    public var errorDescription: String? {
        switch self {
        case .nothingToSave: return "Mark a set done or enter a result before saving."
        case .noActiveWorkout: return "There is no workout in progress."
        case .missingName: return "Enter a name."
        }
    }
}

/// The single source of truth for the app. Every change is written to disk immediately.
@Observable
public final class WorkoutStore {
    public private(set) var data: AppData
    public private(set) var restTimer = RestTimer()
    /// A problem the user should see, such as a failed save.
    public var errorMessage: String?

    @ObservationIgnored private let file: DataFile?
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored public let timeZone: TimeZone

    /// Pass a nil file to keep everything in memory, as previews and tests do.
    public init(file: DataFile?, timeZone: TimeZone = .current, now: @escaping () -> Date = { Date() }) {
        self.file = file
        self.timeZone = timeZone
        self.now = now
        data = AppData()
        guard let file else { return }
        do {
            data = try file.load() ?? AppData()
        } catch {
            do {
                let backup = try file.setAside(now: now())
                errorMessage = "Your saved data could not be read. It was kept as \(backup.lastPathComponent)."
            } catch {
                errorMessage = "Your saved data could not be read: \(error.localizedDescription)"
            }
        }
    }

    public var library: Library { Library(data: data) }
    public var today: Day { Day(now(), timeZone: timeZone) }
    public var currentDate: Date { now() }
    public var session: ActiveSession? { data.activeSession }
    public var suggestion: Suggestion {
        Planning.suggestion(data: data, library: library, now: now(), timeZone: timeZone)
    }

    private func change(_ body: (inout AppData) -> Void) {
        body(&data)
        guard let file else { return }
        do {
            try file.save(data)
        } catch {
            errorMessage = "Could not save: \(error.localizedDescription)"
        }
    }

    private func changeSession(_ body: (inout ActiveSession) -> Void) {
        guard data.activeSession != nil else { return }
        change { body(&$0.activeSession!) }
    }

    private func builder(unit: WeightUnit? = nil) -> SessionBuilder {
        SessionBuilder(
            data: data, library: library, day: data.activeSession?.day ?? today,
            unit: unit ?? data.activeSession?.unit ?? data.settings.weightUnit
        )
    }

    // MARK: - Starting and stacking

    /// Starts a workout from a stack of blocks. Does nothing and returns false if a workout with
    /// entered results is already running, so it can never be discarded by accident.
    @discardableResult
    public func startSession(
        blocks: [RoutineBlock], routineID: UUID? = nil, scheduledID: String? = nil, name: String? = nil
    ) -> Bool {
        if data.activeSession?.hasResult == true { return false }
        let builder = SessionBuilder(
            data: data, library: library, day: today, unit: data.settings.weightUnit
        )
        let built = unique(blocks).compactMap(builder.block)
        let started = ActiveSession(
            routineID: routineID, customName: name, scheduledID: scheduledID,
            startedAt: now(), day: today, unit: data.settings.weightUnit, blocks: built
        )
        restTimer.stop()
        change { $0.activeSession = started }
        return true
    }

    @discardableResult
    public func start(_ routine: Routine, scheduledID: String? = nil) -> Bool {
        startSession(blocks: routine.blocks, routineID: routine.id, scheduledID: scheduledID, name: routine.name)
    }

    /// Adds blocks to the running workout, or starts one. Entered sets are left untouched.
    public func addBlocks(_ entries: [RoutineBlock]) {
        guard let session = data.activeSession else {
            startSession(blocks: entries)
            return
        }
        let present = Set(session.blocks.map(\.blockID))
        let added = unique(entries).filter { !present.contains($0.blockID) }.compactMap(builder().block)
        guard !added.isEmpty else { return }
        changeSession {
            $0.blocks.append(contentsOf: added)
            // A stack that no longer matches the saved workout gets a title built from its blocks.
            $0.customName = nil
        }
    }

    private func unique(_ entries: [RoutineBlock]) -> [RoutineBlock] {
        var seen = Set<String>()
        return entries.filter { seen.insert($0.blockID).inserted }
    }

    public func removeBlock(_ blockID: UUID) {
        changeSession {
            $0.blocks.removeAll { $0.id == blockID }
            $0.customName = nil
        }
    }

    /// Moves a block earlier (negative offset) or later in the stack.
    public func moveBlock(_ blockID: UUID, by offset: Int) {
        changeSession { session in
            guard let index = session.blocks.firstIndex(where: { $0.id == blockID }) else { return }
            let target = min(max(index + offset, 0), session.blocks.count - 1)
            let block = session.blocks.remove(at: index)
            session.blocks.insert(block, at: target)
        }
    }

    // MARK: - Exercises and sets

    public func addExercise(_ exerciseID: String, toBlock blockID: UUID) {
        guard let block = data.activeSession?.blocks.first(where: { $0.id == blockID }),
              !block.exercises.contains(where: { $0.exerciseID == exerciseID }) else { return }
        let prescription = Prescription(exerciseID: exerciseID, sets: 3, repMin: 8, repMax: 12, restSeconds: 90)
        let added = builder().exercise(prescription, program: block.program, phase: block.phase)
        changeSession { session in
            guard let index = session.blocks.firstIndex(where: { $0.id == blockID }) else { return }
            session.blocks[index].exercises.append(added)
        }
    }

    public func removeExercise(_ exerciseID: UUID) {
        changeSession { session in
            for index in session.blocks.indices {
                session.blocks[index].exercises.removeAll { $0.id == exerciseID }
            }
        }
    }

    private func changeExercise(_ exerciseID: UUID, _ body: (inout SessionExercise) -> Void) {
        changeSession { session in
            for blockIndex in session.blocks.indices {
                if let index = session.blocks[blockIndex].exercises.firstIndex(where: { $0.id == exerciseID }) {
                    body(&session.blocks[blockIndex].exercises[index])
                    return
                }
            }
        }
    }

    public func addSet(to exerciseID: UUID) {
        changeExercise(exerciseID) { exercise in
            let last = exercise.sets.last
            exercise.sets.append(SetEntry(weight: last?.weight, reps: last?.reps, rir: last?.rir))
        }
    }

    public func removeLastSet(from exerciseID: UUID) {
        changeExercise(exerciseID) { exercise in
            if exercise.sets.count > 1 { exercise.sets.removeLast() }
        }
    }

    public func updateSet(_ setID: UUID, in exerciseID: UUID, _ body: (inout SetEntry) -> Void) {
        changeExercise(exerciseID) { exercise in
            guard let index = exercise.sets.firstIndex(where: { $0.id == setID }) else { return }
            let before = exercise.sets[index]
            body(&exercise.sets[index])
            if exercise.sets[index] != before { exercise.sets[index].isEdited = true }
        }
    }

    /// Marks a set done or not. Finishing a set starts that exercise's rest countdown.
    public func toggleDone(_ setID: UUID, in exerciseID: UUID) {
        // Read before changing: touching `data` inside a change is an exclusivity crash.
        let library = self.library
        var rest: (seconds: Int, label: String)?
        changeExercise(exerciseID) { exercise in
            guard let index = exercise.sets.firstIndex(where: { $0.id == setID }) else { return }
            exercise.sets[index].isDone.toggle()
            if exercise.sets[index].isDone {
                let name = library.exercise(exercise.exerciseID)?.name ?? "Exercise"
                rest = (exercise.prescription.restSeconds, "\(name), set \(index + 1)")
            }
        }
        if let rest {
            restTimer.start(seconds: rest.seconds, label: rest.label, now: now())
        }
    }

    public func setSessionNotes(_ notes: String) {
        changeSession { $0.notes = notes }
    }

    public func setSessionDay(_ day: Day) {
        changeSession { $0.day = day }
    }

    // MARK: - Rest timer

    public func startRest(seconds: Int, label: String) {
        restTimer.start(seconds: seconds, label: label, now: now())
    }

    public func toggleRestPause() {
        if restTimer.isPaused {
            restTimer.resume(now: now())
        } else {
            restTimer.pause(now: now())
        }
    }

    public func extendRest(seconds: Int = 15) {
        restTimer.extend(seconds: seconds, now: now())
    }

    public func stopRest() {
        restTimer.stop()
    }

    // MARK: - Finishing

    /// Minutes since the workout started, when that is a believable duration.
    public var elapsedMinutes: Int? {
        guard let session = data.activeSession else { return nil }
        let minutes = Int((now().timeIntervalSince(session.startedAt) / 60).rounded())
        return (1...240).contains(minutes) ? minutes : nil
    }

    public func discardSession() {
        restTimer.stop()
        change { $0.activeSession = nil }
    }

    /// Saves one log covering every block that has results. Untouched blocks are left out.
    @discardableResult
    public func finishSession(durationMinutes: Int?) throws -> WorkoutLog {
        guard let session = data.activeSession else { throw StoreError.noActiveWorkout }
        let library = self.library
        var exercises: [LoggedExercise] = []
        var blockIDs: [String] = []

        for block in session.blocks {
            let logged = block.exercises.compactMap { entry -> LoggedExercise? in
                let sets = entry.sets.filter(\.hasResult).map {
                    LoggedSet(weight: $0.weight, reps: $0.reps, rir: $0.rir)
                }
                guard !sets.isEmpty else { return nil }
                let exercise = library.exerciseOrPlaceholder(entry.exerciseID)
                return LoggedExercise(
                    exerciseID: entry.exerciseID, name: exercise.name, isTimed: exercise.isTimed,
                    blockID: block.blockID, sets: sets
                )
            }
            if !logged.isEmpty {
                exercises.append(contentsOf: logged)
                blockIDs.append(block.blockID)
            }
        }
        guard !exercises.isEmpty else { throw StoreError.nothingToSave }

        // Skipped blocks must not appear in the saved name.
        let trained = session.blocks.filter { blockIDs.contains($0.blockID) }
        let name = trained.count == session.blocks.count
            ? session.title
            : trained.map(\.shortName).joined(separator: " + ")
        let log = WorkoutLog(
            day: session.day, name: name, blockIDs: blockIDs, routineID: session.routineID,
            scheduledID: session.scheduledID, unit: session.unit, durationMinutes: durationMinutes,
            notes: session.notes.trimmingCharacters(in: .whitespacesAndNewlines),
            exercises: exercises, createdAt: now()
        )
        restTimer.stop()
        change {
            $0.logs.append(log)
            $0.sortRecords()
            $0.activeSession = nil
        }
        return log
    }

    // MARK: - Saved workouts, blocks and exercises

    /// The running stack in saved-workout form, keeping any exercise changes.
    public func currentStack() -> [RoutineBlock] {
        guard let session = data.activeSession else { return [] }
        let library = self.library
        return session.blocks.map { block in
            let items = block.exercises.map(\.prescription)
            let unchanged = library.block(block.blockID)?.items == items
            return RoutineBlock(blockID: block.blockID, items: unchanged ? nil : items)
        }
    }

    /// Creates a saved workout, or replaces the one with the same id.
    @discardableResult
    public func saveRoutine(id: UUID = UUID(), name: String, blocks: [RoutineBlock]) throws -> Routine {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw StoreError.missingName }
        guard !blocks.isEmpty else { throw StoreError.nothingToSave }
        let routine = Routine(id: id, name: trimmed, blocks: unique(blocks))
        change { data in
            if let index = data.routines.firstIndex(where: { $0.id == id }) {
                data.routines[index] = routine
            } else {
                data.routines.append(routine)
            }
        }
        return routine
    }

    public func deleteRoutine(_ id: UUID) {
        change { data in
            data.routines.removeAll { $0.id == id }
            data.schedule.rotation.removeAll { $0 == id }
            data.plannedWorkouts.removeAll { $0.routineID == id }
        }
    }

    public func saveCustomBlock(_ block: WorkoutBlock) throws {
        guard !block.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw StoreError.missingName
        }
        guard !block.items.isEmpty else { throw StoreError.nothingToSave }
        change { data in
            if let index = data.customBlocks.firstIndex(where: { $0.id == block.id }) {
                data.customBlocks[index] = block
            } else {
                data.customBlocks.append(block)
            }
        }
    }

    /// Removes a custom block and takes it out of saved workouts. History is unaffected.
    public func deleteCustomBlock(_ id: String) {
        change { data in
            data.customBlocks.removeAll { $0.id == id }
            for index in data.routines.indices {
                data.routines[index].blocks.removeAll { $0.blockID == id }
            }
            let emptied = Set(data.routines.filter { $0.blocks.isEmpty }.map(\.id))
            data.routines.removeAll { emptied.contains($0.id) }
            data.schedule.rotation.removeAll { emptied.contains($0) }
        }
    }

    public func saveCustomExercise(_ exercise: Exercise) throws {
        guard !exercise.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw StoreError.missingName
        }
        change { data in
            if let index = data.customExercises.firstIndex(where: { $0.id == exercise.id }) {
                data.customExercises[index] = exercise
            } else {
                data.customExercises.append(exercise)
            }
        }
    }

    // MARK: - History and measurements

    public func updateLog(_ log: WorkoutLog) {
        change { data in
            guard let index = data.logs.firstIndex(where: { $0.id == log.id }) else { return }
            data.logs[index] = log
            data.sortRecords()
        }
    }

    public func deleteLog(_ id: UUID) {
        change { $0.logs.removeAll { $0.id == id } }
    }

    public func addMeasurement(_ measurement: BodyMeasurement) throws {
        guard measurement.left != nil || measurement.right != nil else { throw StoreError.nothingToSave }
        change {
            $0.measurements.append(measurement)
            $0.sortRecords()
        }
    }

    public func deleteMeasurement(_ id: UUID) {
        change { $0.measurements.removeAll { $0.id == id } }
    }

    // MARK: - To-dos

    /// Creates a to-do, or replaces the one with the same id.
    public func saveTodo(_ todo: TodoItem) throws {
        var saved = todo
        saved.text = todo.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !saved.text.isEmpty else { throw StoreError.missingName }
        saved.estimatedMinutes = todo.estimatedMinutes.flatMap { $0 > 0 ? min($0, 720) : nil }
        change { data in
            if let index = data.todos.firstIndex(where: { $0.id == saved.id }) {
                data.todos[index] = saved
            } else {
                data.todos.append(saved)
            }
        }
    }

    public func deleteTodo(_ id: UUID) {
        change { $0.todos.removeAll { $0.id == id } }
    }

    /// Open tasks first, then must-dos before bonuses, then in the order added.
    public func todos(on day: Day) -> [TodoItem] {
        data.todos.filter { $0.day == day }.sorted { first, second in
            if first.isDone != second.isDone { return !first.isDone }
            if first.tier != second.tier { return first.tier == .floor }
            return first.createdAt < second.createdAt
        }
    }

    /// Moves unfinished tasks to the next day and returns how many moved.
    @discardableResult
    public func carryOverTodos(from day: Day) -> Int {
        let open = Set(data.todos.filter { $0.day == day && !$0.isDone }.map(\.id))
        guard !open.isEmpty else { return 0 }
        change { data in
            for index in data.todos.indices where open.contains(data.todos[index].id) {
                data.todos[index].day = day.adding(days: 1)
            }
        }
        return open.count
    }

    // MARK: - Schedule

    public func setSchedule(_ schedule: TrainingSchedule) {
        change { $0.schedule = schedule }
    }

    public func addPlannedWorkout(_ workout: PlannedWorkout) {
        change { $0.plannedWorkouts.append(workout) }
    }

    public func deletePlannedWorkout(_ id: UUID) {
        change { $0.plannedWorkouts.removeAll { $0.id == id } }
    }

    // MARK: - Settings

    public func setWeightUnit(_ unit: WeightUnit) {
        change { data in
            data.settings.weightUnit = unit
            guard var session = data.activeSession, session.unit != unit else { return }
            for blockIndex in session.blocks.indices {
                for exerciseIndex in session.blocks[blockIndex].exercises.indices {
                    for setIndex in session.blocks[blockIndex].exercises[exerciseIndex].sets.indices {
                        let weight = session.blocks[blockIndex].exercises[exerciseIndex].sets[setIndex].weight
                        session.blocks[blockIndex].exercises[exerciseIndex].sets[setIndex].weight =
                            weight.map { WeightUnit.convert($0, from: session.unit, to: unit) }
                    }
                }
            }
            session.unit = unit
            data.activeSession = session
        }
    }

    public func setLengthUnit(_ unit: LengthUnit) {
        change { $0.settings.lengthUnit = unit }
    }

    /// Applies a phase choice, resizing exercises in the running workout that have no results yet.
    public func setPhase(_ phase: PhaseSetting, for program: Program) {
        change { data in
            switch program {
            case .upperBody: data.settings.upperBodyPhase = phase
            case .forearm: data.settings.forearmPhase = phase
            case .home, .custom: break
            }
        }
        guard let session = data.activeSession else { return }
        let builder = builder()
        let resolved = Training.phase(for: program, on: session.day, data: data, library: library)
        changeSession { session in
            for index in session.blocks.indices where session.blocks[index].program == program {
                session.blocks[index].phase = resolved
                session.blocks[index].exercises = session.blocks[index].exercises.map { exercise in
                    exercise.hasResult
                        ? exercise
                        : builder.exercise(exercise.prescription, program: program, phase: resolved)
                }
            }
        }
    }

    // MARK: - Backup and import

    public func exportData() throws -> Data {
        try DataFile.encode(data)
    }

    /// Restores a backup from this app (replacing everything) or merges an Iron Log export.
    /// Returns a message describing what happened.
    @discardableResult
    public func importData(_ bytes: Data) throws -> String {
        if let backup = try? DataFile.decode(bytes), backup.format == AppData.formatIdentifier {
            restTimer.stop()
            change { $0 = backup }
            return "Backup restored."
        }
        var merged = data
        let summary = try IronLogImporter.merge(bytes, into: &merged, now: now())
        change { $0 = merged }
        return summary.description
    }

    /// True when importing these bytes would replace current data rather than add to it.
    public static func isBackup(_ bytes: Data) -> Bool {
        (try? DataFile.decode(bytes))?.format == AppData.formatIdentifier
    }
}
