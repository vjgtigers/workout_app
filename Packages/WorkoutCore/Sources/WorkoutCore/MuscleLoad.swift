import Foundation

/// How strongly to highlight each muscle, from 0 (not used) to 1.
public enum MuscleLoad {
    public static let primary = 1.0
    /// Low enough that the body shows a supporting muscle in yellow, clearly apart from a main muscle's red.
    public static let secondary = 0.3

    /// Whether a muscle is a main muscle, a supporting one or not used, for a load from `highlight`.
    public static func roleName(of load: Double?) -> String? {
        guard let load, load > 0 else { return nil }
        return load >= primary ? "Main muscle" : "Supporting muscle"
    }

    /// What a list of exercises works. A muscle keeps its strongest role.
    public static func highlight(_ exercises: [Exercise]) -> [Muscle: Double] {
        var load: [Muscle: Double] = [:]
        for exercise in exercises {
            for muscle in exercise.secondaryMuscles {
                load[muscle] = max(load[muscle] ?? 0, secondary)
            }
            for muscle in exercise.primaryMuscles {
                load[muscle] = primary
            }
        }
        return load
    }

    /// Hard sets per muscle in the week containing `day`; a secondary muscle counts half.
    public static func weeklySets(containing day: Day, logs: [WorkoutLog], library: Library) -> [Muscle: Double] {
        let start = day.startOfWeek
        let end = start.adding(days: 7)
        var sets: [Muscle: Double] = [:]
        for log in logs where log.day >= start && log.day < end {
            for logged in log.exercises {
                guard let exercise = library.exercise(logged.exerciseID) else { continue }
                let count = Double(logged.sets.filter(\.isDone).count)
                guard count > 0 else { continue }
                for muscle in exercise.primaryMuscles {
                    sets[muscle, default: 0] += count
                }
                for muscle in exercise.secondaryMuscles {
                    sets[muscle, default: 0] += count / 2
                }
            }
        }
        return sets
    }

    /// Scales values so the busiest muscle reads 1.
    public static func normalized(_ values: [Muscle: Double]) -> [Muscle: Double] {
        guard let highest = values.values.max(), highest > 0 else { return [:] }
        return values.mapValues { $0 / highest }
    }
}
