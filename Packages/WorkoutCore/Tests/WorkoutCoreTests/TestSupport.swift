import Foundation
import XCTest
@testable import WorkoutCore

let utc = TimeZone(secondsFromGMT: 0)!

func day(_ text: String) -> Day {
    Day(text)!
}

func noon(_ text: String) -> Date {
    day(text).date(in: utc)
}

/// A clock tests can move forward.
final class TestClock {
    var now: Date

    init(_ text: String) {
        // A fraction of a second, as real clocks have, so saving is tested for precision.
        now = noon(text).addingTimeInterval(0.125)
    }

    func advance(days: Int = 0, seconds: TimeInterval = 0) {
        now = now.addingTimeInterval(Double(days) * 86_400 + seconds)
    }
}

func makeStore(_ clock: TestClock, file: DataFile? = nil) -> WorkoutStore {
    WorkoutStore(file: file, timeZone: utc) { clock.now }
}

/// The repository root, found from this file's location.
let repositoryRoot = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()  // WorkoutCoreTests
    .deletingLastPathComponent()  // Tests
    .deletingLastPathComponent()  // WorkoutCore
    .deletingLastPathComponent()  // Packages
    .deletingLastPathComponent()

extension WorkoutStore {
    /// Marks the first set of the given exercise done with a result.
    func completeFirstSet(of exerciseID: String, weight: Double = 50, reps: Int = 10) {
        guard let exercise = session?.blocks.flatMap(\.exercises).first(where: { $0.exerciseID == exerciseID })
        else { return XCTFail("\(exerciseID) is not in the workout") }
        updateSet(exercise.sets[0].id, in: exercise.id) {
            $0.weight = weight
            $0.reps = reps
        }
        toggleDone(exercise.sets[0].id, in: exercise.id)
    }

    func sessionExercise(_ exerciseID: String) -> SessionExercise? {
        session?.blocks.flatMap(\.exercises).first { $0.exerciseID == exerciseID }
    }
}
