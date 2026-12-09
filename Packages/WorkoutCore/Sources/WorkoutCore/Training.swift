import Foundation

public struct LastPerformance {
    public let day: Day
    public let unit: WeightUnit
    public let sets: [LoggedSet]
}

/// One finished set, ranked by weight times reps.
public struct BestSet: Hashable {
    public let weight: Double
    public let reps: Int

    /// Weight times reps. A set with no weight, such as a push-up, counts as 1 so more reps still wins.
    public var score: Double { (weight > 0 ? weight : 1) * Double(reps) }

    /// Higher score first; at the same score the heavier set is the better one.
    func isBetter(than other: BestSet) -> Bool {
        score != other.score ? score > other.score : weight > other.weight
    }
}

public struct ProgressPoint: Identifiable, Hashable {
    public let id: UUID
    public let day: Day
    /// Heaviest weight, or longest hold for timed exercises.
    public let topValue: Double
    public let totalReps: Int
    /// The finished set with the highest weight times reps. Nil for timed exercises.
    public let bestSet: BestSet?
}

/// Training rules: phases, set counts, progression and history.
public enum Training {
    public static func rampUpDays(for program: Program) -> Int {
        switch program {
        case .upperBody: return 14
        case .forearm: return 21
        case .home, .custom: return 0
        }
    }

    public static func phase(for program: Program, on day: Day, data: AppData, library: Library) -> TrainingPhase {
        let setting: PhaseSetting
        switch program {
        case .upperBody: setting = data.settings.upperBodyPhase
        case .forearm: setting = data.settings.forearmPhase
        case .home, .custom: return .standard
        }

        switch setting {
        case .rampUp: return .rampUp
        case .standard: return .standard
        case .finisher: return program == .forearm ? .finisher : .standard
        case .automatic: break
        }

        var starts = data.logs
            .filter { includes($0, program: program, library: library) }
            .map(\.day)
        if program == .upperBody, let scheduled = data.schedule.startDay {
            starts.append(scheduled)
        }
        guard let first = starts.min() else { return .rampUp }
        return day < first.adding(days: rampUpDays(for: program)) ? .rampUp : .standard
    }

    public static func includes(_ log: WorkoutLog, program: Program, library: Library) -> Bool {
        log.blockIDs.contains { library.block($0)?.program == program }
    }

    public static func setCount(_ prescription: Prescription, phase: TrainingPhase) -> Int {
        switch phase {
        case .rampUp: return prescription.rampUpSets
        case .standard: return prescription.sets
        case .finisher: return prescription.finisherSets
        }
    }

    /// Reps in reserve to aim for, shown as a hint.
    public static func targetRIR(for program: Program, phase: TrainingPhase) -> String {
        switch (program, phase) {
        case (.upperBody, .rampUp): return "3"
        case (.upperBody, _): return "2"
        case (.forearm, .rampUp): return "2"
        case (.forearm, _): return "0–2"
        case (.home, _): return "2"
        case (.custom, _): return "1–2"
        }
    }

    public static func prefilledRIR(for program: Program, phase: TrainingPhase) -> Double? {
        guard phase == .rampUp else { return nil }
        switch program {
        case .upperBody: return 3
        case .forearm: return 2
        case .home, .custom: return nil
        }
    }

    public static func targetLabel(_ prescription: Prescription, exercise: Exercise, phase: TrainingPhase) -> String {
        let range = prescription.repMin == prescription.repMax
            ? "\(prescription.repMin)"
            : "\(prescription.repMin)–\(prescription.repMax)"
        let unit = exercise.isTimed ? " sec" : ""
        let side = exercise.isPerSide ? " / side" : ""
        return "\(setCount(prescription, phase: phase)) × \(range)\(unit)\(side)"
    }

    /// The newest logged sets for an exercise. `logs` must be newest first.
    public static func lastPerformance(of exerciseID: String, in logs: [WorkoutLog]) -> LastPerformance? {
        for log in logs {
            if let match = log.exercises.first(where: { $0.exerciseID == exerciseID && !$0.sets.isEmpty }) {
                return LastPerformance(day: log.day, unit: log.unit, sets: match.sets)
            }
        }
        return nil
    }

    public static func isReadyToProgress(
        _ prescription: Prescription, exercise: Exercise, sets: [SetEntry], phase: TrainingPhase
    ) -> Bool {
        guard phase != .rampUp, !exercise.isTimed, !sets.isEmpty else { return false }
        return sets.allSatisfy { $0.isDone && ($0.reps ?? 0) >= prescription.repMax }
    }

    /// Oldest first, with weights expressed in `unit`.
    public static func progress(
        of exerciseID: String, in logs: [WorkoutLog], unit: WeightUnit
    ) -> [ProgressPoint] {
        logs.reversed().compactMap { log in
            let sets = log.exercises.filter { $0.exerciseID == exerciseID }.flatMap(\.sets)
            guard !sets.isEmpty else { return nil }
            let timed = log.exercises.contains { $0.exerciseID == exerciseID && $0.isTimed }
            let values = sets.map { set -> Double in
                timed
                    ? Double(set.reps ?? 0)
                    : WeightUnit.convert(set.weight ?? 0, from: log.unit, to: unit)
            }
            let ranked = timed ? [] : sets.compactMap { set -> BestSet? in
                guard set.isDone, let reps = set.reps, reps > 0 else { return nil }
                return BestSet(weight: WeightUnit.convert(set.weight ?? 0, from: log.unit, to: unit), reps: reps)
            }
            return ProgressPoint(
                id: log.id, day: log.day, topValue: values.max() ?? 0,
                totalReps: sets.reduce(0) { $0 + ($1.reps ?? 0) },
                bestSet: ranked.reduce(nil) { best, set in
                    guard let best else { return set }
                    return set.isBetter(than: best) ? set : best
                }
            )
        }
    }

    /// The best set across every session, and the day it was done. If two sessions tie, the later one.
    public static func bestSet(in points: [ProgressPoint]) -> (day: Day, set: BestSet)? {
        var best: (day: Day, set: BestSet)?
        for point in points {
            guard let set = point.bestSet else { continue }
            if let current = best?.set, current.isBetter(than: set) { continue }
            best = (point.day, set)
        }
        return best
    }

    /// Completed sets for a program in the Monday-to-Sunday week containing `day`.
    public static func weeklySets(
        for program: Program, containing day: Day, logs: [WorkoutLog], library: Library
    ) -> Int {
        let start = day.startOfWeek
        let end = start.adding(days: 7)
        var total = 0
        for log in logs where log.day >= start && log.day < end {
            for exercise in log.exercises where library.block(exercise.blockID ?? "")?.program == program {
                total += exercise.sets.filter(\.isDone).count
            }
        }
        return total
    }

    public static func weeklyTarget(for program: Program, phase: TrainingPhase, library: Library) -> String {
        if program == .forearm {
            switch phase {
            case .rampUp: return "8–10"
            case .standard: return "16"
            case .finisher: return "14–16"
            }
        }
        let total = library.blocks(in: program)
            .flatMap(\.items)
            .filter { !$0.isOptional }
            .reduce(0) { $0 + setCount($1, phase: phase) }
        return "\(total)"
    }
}
