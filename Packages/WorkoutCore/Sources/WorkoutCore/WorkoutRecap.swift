import Foundation

/// What a saved workout added up to, and how it compares with the last time the same blocks were trained.
/// Shown right after a workout is saved, and again from History.
public struct WorkoutRecap: Hashable {
    /// Different exercises, so one done in two blocks counts once.
    public let exerciseCount: Int
    /// Finished sets.
    public let setCount: Int
    /// Weight times reps over the finished sets, in the workout's unit. Timed and bodyweight sets add nothing.
    public let volume: Double
    /// Reps over the finished sets, not counting timed holds.
    public let reps: Int
    /// The last earlier workout with the same blocks. Nil when this is the first.
    public let previousDay: Day?
    /// How this workout compares with that one: volume (or reps, when there is no weight), then sets.
    public let changes: [RecapChange]

    /// `history` is every saved workout, in any order; it may include `log` itself.
    public init(log: WorkoutLog, history: [WorkoutLog]) {
        let totals = Totals(log)
        exerciseCount = Set(log.exercises.map(\.exerciseID)).count
        setCount = totals.sets
        volume = totals.volume
        reps = totals.reps

        guard let previous = Self.previous(to: log, in: history) else {
            previousDay = nil
            changes = []
            return
        }
        let before = Totals(previous)
        let previousVolume = WeightUnit.convert(before.volume, from: previous.unit, to: log.unit)
        var changes: [RecapChange] = []
        if totals.volume > 0 && previousVolume > 0 {
            changes.append(.percent((totals.volume - previousVolume) / previousVolume, of: "volume"))
        } else if totals.reps > 0 && before.reps > 0 {
            changes.append(.count(totals.reps - before.reps, of: "rep"))
        }
        changes.append(.count(totals.sets - before.sets, of: "set"))
        previousDay = previous.day
        self.changes = changes
    }

    /// The newest workout before `log` that trained exactly the same blocks.
    private static func previous(to log: WorkoutLog, in history: [WorkoutLog]) -> WorkoutLog? {
        guard !log.blockIDs.isEmpty else { return nil }
        let blocks = Set(log.blockIDs)
        return history
            .filter { $0.id != log.id && ($0.day, $0.createdAt) < (log.day, log.createdAt) && Set($0.blockIDs) == blocks }
            .max { ($0.day, $0.createdAt) < ($1.day, $1.createdAt) }
    }

    private struct Totals {
        var sets = 0
        var volume = 0.0
        var reps = 0

        init(_ log: WorkoutLog) {
            for exercise in log.exercises {
                for set in exercise.sets where set.isDone {
                    sets += 1
                    guard !exercise.isTimed, let setReps = set.reps else { continue }
                    reps += setReps
                    volume += (set.weight ?? 0) * Double(setReps)
                }
            }
        }
    }
}

/// One line of a recap's comparison, such as "6% more volume".
public struct RecapChange: Hashable {
    public enum Direction: Hashable {
        case up, down, same
    }

    public let direction: Direction
    public let text: String

    /// "6% more volume", "4% less volume" or "Same volume", to the nearest whole percent.
    static func percent(_ fraction: Double, of measure: String) -> RecapChange {
        let percent = Int((fraction * 100).rounded())
        if percent > 0 { return RecapChange(direction: .up, text: "\(percent)% more \(measure)") }
        if percent < 0 { return RecapChange(direction: .down, text: "\(-percent)% less \(measure)") }
        return RecapChange(direction: .same, text: "Same \(measure)")
    }

    /// "2 more sets", "1 fewer set" or "Same number of sets".
    static func count(_ difference: Int, of noun: String) -> RecapChange {
        let size = abs(difference)
        let word = size == 1 ? noun : noun + "s"
        if difference > 0 { return RecapChange(direction: .up, text: "\(size) more \(word)") }
        if difference < 0 { return RecapChange(direction: .down, text: "\(size) fewer \(word)") }
        return RecapChange(direction: .same, text: "Same number of \(noun)s")
    }
}
