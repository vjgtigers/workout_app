import Foundation

public struct ImportSummary: Equatable {
    public var workouts = 0
    public var measurements = 0
    public var todos = 0
    public var customBlocks = 0

    public var description: String {
        "Added \(workouts) workouts, \(measurements) measurements, \(todos) to-dos and \(customBlocks) custom blocks."
    }
}

public enum ImportError: LocalizedError, Equatable {
    case unrecognizedFile

    public var errorDescription: String? {
        "This is not an Iron Log export or a backup from this app."
    }
}

/// Merges an Iron Log "Export JSON" file into the app's data. Records already present are skipped,
/// so importing the same file twice adds nothing.
public enum IronLogImporter {
    private static let plannerPlanID = "workout-planner"
    private static let forearmPlanID = "forearm-density"
    private static let forearmBlocks = ["session-a": "forearm-a", "session-b": "forearm-b"]
    private static let upperTypes = ["upper-a", "legs-shoulders", "upper-b"]

    public static func merge(_ bytes: Data, into data: inout AppData, now: Date) throws -> ImportSummary {
        guard let export = try? JSONDecoder().decode(Export.self, from: bytes) else {
            throw ImportError.unrecognizedFile
        }
        var summary = ImportSummary()
        let blockIDs = importCustomPlans(export.plans, into: &data, summary: &summary)
        importLogs(export.logs ?? [], blockIDs: blockIDs, into: &data, now: now, summary: &summary)
        importMeasurements(export.measurements ?? [], into: &data, now: now, summary: &summary)
        importTodos(export.todos ?? [], into: &data, now: now, summary: &summary)
        importSettings(export, into: &data)
        data.sortRecords()
        return summary
    }

    // MARK: - Plans

    /// Returns a map from "planID/sessionID" to the matching block id.
    private static func importCustomPlans(
        _ plans: [Export.Plan], into data: inout AppData, summary: inout ImportSummary
    ) -> [String: String] {
        var blockIDs: [String: String] = [:]
        for (sessionID, blockID) in forearmBlocks {
            blockIDs["\(forearmPlanID)/\(sessionID)"] = blockID
        }

        for plan in plans where plan.id != forearmPlanID {
            for session in plan.sessions ?? [] {
                let blockID = "ironlog-\(plan.id)-\(session.id)"
                blockIDs["\(plan.id)/\(session.id)"] = blockID
                guard !data.customBlocks.contains(where: { $0.id == blockID }) else { continue }

                let items = (session.exercises ?? []).map { exercise -> Prescription in
                    let known = Library(data: data).exercise(exercise.id) != nil
                    if !known {
                        data.customExercises.append(Exercise(
                            id: exercise.id, name: exercise.name ?? exercise.id,
                            isPerSide: exercise.perSide ?? false, cue: exercise.cue ?? "",
                            steps: exercise.steps ?? [], guideURL: nonEmpty(exercise.guideUrl)
                        ))
                    }
                    return Prescription(
                        exerciseID: exercise.id, sets: exercise.setsStandard?.int ?? 3,
                        repMin: exercise.repMin?.int ?? 8, repMax: exercise.repMax?.int ?? 12,
                        restSeconds: exercise.restSec?.int ?? 90, rampUpSets: exercise.setsRampUp?.int,
                        finisherSets: exercise.setsFinisher4x?.int
                    )
                }
                guard !items.isEmpty else { continue }
                data.customBlocks.append(WorkoutBlock(
                    id: blockID, name: "\(plan.name ?? "Plan"): \(session.name ?? session.id)",
                    shortName: session.shortName ?? session.name, focus: session.focus ?? "", items: items
                ))
                summary.customBlocks += 1
            }
        }
        return blockIDs
    }

    // MARK: - Records

    private static func importLogs(
        _ logs: [Export.Log], blockIDs: [String: String], into data: inout AppData, now: Date,
        summary: inout ImportSummary
    ) {
        var existing = Set(data.logs.map(\.id))
        let library = Library(data: data)
        let exerciseIDsByName = Dictionary(
            Catalog.exercises.map { ($0.name.lowercased(), $0.id) }, uniquingKeysWith: { first, _ in first }
        )

        for log in logs {
            guard let day = log.date.flatMap(Day.init) else { continue }
            let id = stableID(log.id, fallback: "\(day)|\(log.sessionId ?? "")|\(log.createdAt ?? "")")
            guard existing.insert(id).inserted else { continue }

            let blockID = blockID(for: log, blockIDs: blockIDs)
            let exercises = (log.exercises ?? []).compactMap { exercise -> LoggedExercise? in
                let name = exercise.name ?? exercise.exerciseId ?? "Exercise"
                // Upper-body exercises were identified by name; forearm ones already use matching ids.
                let rawID = exercise.exerciseId ?? name
                let exerciseID = library.exercise(rawID) != nil ? rawID : exerciseIDsByName[rawID.lowercased()] ?? rawID
                let sets = (exercise.sets ?? []).map {
                    LoggedSet(
                        weight: $0.weight?.double, reps: $0.reps?.int, rir: $0.rir?.double,
                        isDone: $0.done ?? true
                    )
                }
                guard !sets.isEmpty else { return nil }
                return LoggedExercise(
                    exerciseID: exerciseID, name: name,
                    isTimed: exercise.timed ?? library.exercise(exerciseID)?.isTimed ?? false,
                    blockID: blockID, sets: sets
                )
            }

            data.logs.append(WorkoutLog(
                id: id, day: day, name: log.sessionName ?? "Workout",
                blockIDs: blockID.map { [$0] } ?? [],
                unit: WeightUnit(rawValue: log.unit ?? "") ?? .lb,
                durationMinutes: log.durationMin?.int, notes: log.notes ?? "", exercises: exercises,
                createdAt: timestamp(log.createdAt) ?? now
            ))
            summary.workouts += 1
        }
    }

    private static func blockID(for log: Export.Log, blockIDs: [String: String]) -> String? {
        if log.planId == plannerPlanID {
            if let type = log.sessionTypeId, upperTypes.contains(type) { return type }
            // Scheduled workouts are named "upper-body-<type>-<date>".
            return upperTypes.first { log.sessionId?.hasPrefix("upper-body-\($0)-") == true }
        }
        return blockIDs["\(log.planId ?? "")/\(log.sessionId ?? "")"]
    }

    private static func importMeasurements(
        _ measurements: [Export.Measurement], into data: inout AppData, now: Date, summary: inout ImportSummary
    ) {
        var existing = Set(data.measurements.map(\.id))
        for entry in measurements {
            guard let day = entry.date.flatMap(Day.init) else { continue }
            let id = stableID(entry.id, fallback: "\(day)|\(entry.createdAt ?? "")")
            guard existing.insert(id).inserted else { continue }
            data.measurements.append(BodyMeasurement(
                id: id, day: day, left: entry.left?.double, right: entry.right?.double,
                unit: LengthUnit(rawValue: entry.unit ?? "") ?? .inches,
                bodyWeight: entry.bodyWeight?.double, proteinGrams: entry.dailyProteinG?.int,
                notes: entry.notes ?? "", createdAt: timestamp(entry.createdAt) ?? now
            ))
            summary.measurements += 1
        }
    }

    private static func importTodos(
        _ todos: [Export.Todo], into data: inout AppData, now: Date, summary: inout ImportSummary
    ) {
        var existing = Set(data.todos.map(\.id))
        for entry in todos {
            guard let day = entry.date.flatMap(Day.init), let text = nonEmpty(entry.text) else { continue }
            let id = stableID(entry.id, fallback: "\(day)|\(text)|\(entry.createdAt ?? "")")
            guard existing.insert(id).inserted else { continue }
            data.todos.append(TodoItem(
                id: id, day: day, text: text,
                category: TodoCategory(rawValue: entry.category ?? "") ?? .productivity,
                tier: entry.tier == TodoTier.bonus.rawValue ? .bonus : .floor,
                estimatedMinutes: entry.estimatedMin?.int, isDone: entry.done ?? false,
                createdAt: timestamp(entry.createdAt) ?? now
            ))
            summary.todos += 1
        }
    }

    private static func importSettings(_ export: Export, into data: inout AppData) {
        if let unit = export.settings?.unit.flatMap(WeightUnit.init) {
            data.settings.weightUnit = unit
        }
        if let unit = export.settings?.measurementUnit.flatMap(LengthUnit.init) {
            data.settings.lengthUnit = unit
        }
        let phases: [String: PhaseSetting] = ["ramp_up": .rampUp, "standard": .standard, "finisher_4x": .finisher]
        if let phase = export.settings?.phase.flatMap({ phases[$0] }) {
            data.settings.forearmPhase = phase
        }
        if let phase = export.upperBody?.phase {
            data.settings.upperBodyPhase = phases[phase] ?? .automatic
        }
        if data.schedule.startDay == nil {
            data.schedule.startDay = export.upperBody?.scheduleStartDate.flatMap(Day.init)
        }
    }

    // MARK: - Helpers

    private static func nonEmpty(_ text: String?) -> String? {
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Reuses Iron Log's UUIDs; other ids are hashed so a second import still matches.
    private static func stableID(_ text: String?, fallback: String) -> UUID {
        if let text, let id = UUID(uuidString: text) { return id }
        var bytes = [UInt8](repeating: 0, count: 16)
        // Two FNV-1a passes with different seeds fill the 128 bits.
        for (half, seed) in [UInt64(0xcbf2_9ce4_8422_2325), 0x8422_2325_cbf2_9ce4].enumerated() {
            var hash = seed
            for byte in (text ?? fallback).utf8 {
                hash = (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01b3
            }
            for index in 0..<8 {
                bytes[half * 8 + index] = UInt8(truncatingIfNeeded: hash >> (8 * index))
            }
        }
        return bytes.withUnsafeBytes { UUID(uuid: $0.loadUnaligned(as: uuid_t.self)) }
    }

    private static func timestamp(_ text: String?) -> Date? {
        guard let text else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: text)
    }
}

// MARK: - Iron Log's file format

/// Iron Log stores some numbers as strings when it saved while offline.
private struct LooseNumber: Decodable {
    let double: Double?
    var int: Int? { double.flatMap { Int(exactly: $0.rounded()) } }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = (try? container.decode(Double.self))
            ?? (try? container.decode(String.self)).flatMap(Double.init)
        double = value.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
    }
}

private struct Export: Decodable {
    struct Settings: Decodable {
        let unit: String?
        let measurementUnit: String?
        let phase: String?
    }

    struct UpperBody: Decodable {
        let phase: String?
        let scheduleStartDate: String?
    }

    struct Plan: Decodable {
        struct Session: Decodable {
            let id: String
            let name: String?
            let shortName: String?
            let focus: String?
            let exercises: [PlanExercise]?
        }

        struct PlanExercise: Decodable {
            let id: String
            let name: String?
            let cue: String?
            let steps: [String]?
            let guideUrl: String?
            let perSide: Bool?
            let setsStandard: LooseNumber?
            let setsRampUp: LooseNumber?
            let setsFinisher4x: LooseNumber?
            let repMin: LooseNumber?
            let repMax: LooseNumber?
            let restSec: LooseNumber?
        }

        let id: String
        let name: String?
        let sessions: [Session]?
    }

    struct Log: Decodable {
        struct LogExercise: Decodable {
            struct LogSet: Decodable {
                let weight: LooseNumber?
                let reps: LooseNumber?
                let rir: LooseNumber?
                let done: Bool?
            }

            let exerciseId: String?
            let name: String?
            let timed: Bool?
            let sets: [LogSet]?
        }

        let id: String?
        let date: String?
        let planId: String?
        let sessionId: String?
        let sessionTypeId: String?
        let sessionName: String?
        let unit: String?
        let durationMin: LooseNumber?
        let notes: String?
        let exercises: [LogExercise]?
        let createdAt: String?
    }

    struct Measurement: Decodable {
        let id: String?
        let date: String?
        let left: LooseNumber?
        let right: LooseNumber?
        let unit: String?
        let bodyWeight: LooseNumber?
        let dailyProteinG: LooseNumber?
        let notes: String?
        let createdAt: String?
    }

    struct Todo: Decodable {
        let id: String?
        let date: String?
        let text: String?
        let category: String?
        let tier: String?
        let estimatedMin: LooseNumber?
        let done: Bool?
        let createdAt: String?
    }

    /// Required, which is what tells an Iron Log export apart from other JSON.
    let plans: [Plan]
    let settings: Settings?
    let upperBody: UpperBody?
    let logs: [Log]?
    let measurements: [Measurement]?
    let todos: [Todo]?
}
