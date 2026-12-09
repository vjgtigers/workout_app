import Foundation

/// Turns block definitions into the editable sets of a workout, prefilled from history.
public struct SessionBuilder {
    public let data: AppData
    public let library: Library
    public let day: Day
    public let unit: WeightUnit

    public init(data: AppData, library: Library, day: Day, unit: WeightUnit) {
        self.data = data
        self.library = library
        self.day = day
        self.unit = unit
    }

    /// Returns nil when the block no longer exists.
    public func block(_ entry: RoutineBlock) -> SessionBlock? {
        guard let definition = library.block(entry.blockID) else { return nil }
        let phase = Training.phase(for: definition.program, on: day, data: data, library: library)
        return SessionBlock(
            blockID: definition.id,
            name: definition.name,
            shortName: definition.shortName,
            program: definition.program,
            phase: phase,
            exercises: (entry.items ?? definition.items).map {
                exercise($0, program: definition.program, phase: phase)
            }
        )
    }

    public func exercise(_ prescription: Prescription, program: Program, phase: TrainingPhase) -> SessionExercise {
        let previous = Training.lastPerformance(of: prescription.exerciseID, in: data.logs)
        let isTimed = library.exercise(prescription.exerciseID)?.isTimed ?? false
        let sets = (0..<Training.setCount(prescription, phase: phase)).map { index -> SetEntry in
            let matching = previous.flatMap { index < $0.sets.count ? $0.sets[index] : nil }
            let weight = (matching ?? previous?.sets.first)?.weight.map {
                WeightUnit.convert($0, from: previous?.unit ?? unit, to: unit)
            }
            return SetEntry(
                weight: weight,
                reps: matching?.reps,
                rir: isTimed ? nil : Training.prefilledRIR(for: program, phase: phase)
            )
        }
        return SessionExercise(prescription: prescription, sets: sets)
    }
}
