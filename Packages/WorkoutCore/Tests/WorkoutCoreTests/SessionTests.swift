import XCTest
@testable import WorkoutCore

/// The stacking workflow that replaces Iron Log's two separate pages.
final class SessionTests: XCTestCase {
    private let upper = RoutineBlock(blockID: "upper-a")
    private let forearm = RoutineBlock(blockID: "forearm-a")

    func testAddingABlockKeepsEnteredSets() {
        let store = makeStore(TestClock("2026-12-07"))
        store.startSession(blocks: [upper])
        store.completeFirstSet(of: "flat-dumbbell-press", weight: 60, reps: 8)

        store.addBlocks([forearm, upper])

        XCTAssertEqual(store.session?.blocks.map(\.blockID), ["upper-a", "forearm-a"])
        XCTAssertEqual(store.sessionExercise("flat-dumbbell-press")?.sets[0].weight, 60)
        XCTAssertEqual(store.session?.title, "Upper A + Forearm A")
    }

    func testStartingAgainNeverDiscardsResults() {
        let store = makeStore(TestClock("2026-12-07"))
        store.startSession(blocks: [upper])
        store.completeFirstSet(of: "flat-dumbbell-press")

        XCTAssertFalse(store.startSession(blocks: [forearm]))
        XCTAssertEqual(store.session?.blocks.map(\.blockID), ["upper-a"])

        store.discardSession()
        XCTAssertTrue(store.startSession(blocks: [forearm]))
    }

    func testOneSaveCoversEveryTrainedBlockAndSkipsUntouchedOnes() throws {
        let clock = TestClock("2026-12-07")
        let store = makeStore(clock)
        store.startSession(blocks: [upper, forearm, RoutineBlock(blockID: "upper-b")])
        store.completeFirstSet(of: "flat-dumbbell-press")
        store.completeFirstSet(of: "reverse-ez-bar-curl", weight: 30, reps: 12)
        clock.advance(seconds: 45 * 60)

        XCTAssertEqual(store.elapsedMinutes, 45)
        let log = try store.finishSession(durationMinutes: store.elapsedMinutes)

        XCTAssertEqual(log.blockIDs, ["upper-a", "forearm-a"])
        XCTAssertEqual(log.name, "Upper A + Forearm A")
        XCTAssertEqual(log.exercises.count, 2)
        XCTAssertEqual(log.exercises.map(\.blockID), ["upper-a", "forearm-a"])
        XCTAssertNil(store.session)
        XCTAssertEqual(store.data.logs.count, 1)
    }

    func testPrefilledValuesAreNotSavedUntilUsed() throws {
        let clock = TestClock("2026-12-07")
        let store = makeStore(clock)
        store.startSession(blocks: [forearm])
        XCTAssertThrowsError(try store.finishSession(durationMinutes: nil)) {
            XCTAssertEqual($0 as? StoreError, .nothingToSave)
        }
        store.completeFirstSet(of: "reverse-ez-bar-curl", weight: 30, reps: 12)
        try store.finishSession(durationMinutes: nil)

        clock.advance(days: 7)
        store.startSession(blocks: [forearm])
        XCTAssertEqual(store.sessionExercise("reverse-ez-bar-curl")?.sets.map(\.weight), [30, 30])
        XCTAssertEqual(store.sessionExercise("reverse-ez-bar-curl")?.sets.map(\.reps), [12, nil])
        XCTAssertEqual(store.session?.hasResult, false)
    }

    func testSaveStackAsWorkoutAndRepeatIt() throws {
        let store = makeStore(TestClock("2026-12-07"))
        store.startSession(blocks: [forearm, upper])
        let wristCurl = try XCTUnwrap(store.sessionExercise("seated-barbell-wrist-curl"))
        store.removeExercise(wristCurl.id)

        let saved = try store.saveRoutine(name: "  My mix  ", blocks: store.currentStack())
        store.discardSession()
        store.start(saved)

        XCTAssertEqual(saved.name, "My mix")
        XCTAssertEqual(store.session?.title, "My mix")
        XCTAssertEqual(store.session?.blocks.map(\.blockID), ["forearm-a", "upper-a"])
        XCTAssertNil(store.sessionExercise("seated-barbell-wrist-curl"))
        XCTAssertNil(saved.blocks[1].items, "an unchanged block keeps following its definition")
        XCTAssertTrue(store.data.routines.contains(saved))
    }

    func testMovingAndRemovingBlocks() {
        let store = makeStore(TestClock("2026-12-07"))
        store.startSession(blocks: [upper, forearm])
        store.moveBlock(store.session!.blocks[1].id, by: -1)
        XCTAssertEqual(store.session?.blocks.map(\.blockID), ["forearm-a", "upper-a"])
        store.moveBlock(store.session!.blocks[0].id, by: -5)
        XCTAssertEqual(store.session?.blocks.map(\.blockID), ["forearm-a", "upper-a"])
        store.removeBlock(store.session!.blocks[0].id)
        XCTAssertEqual(store.session?.blocks.map(\.blockID), ["upper-a"])
    }

    func testFinishingASetStartsItsRestCountdown() {
        let clock = TestClock("2026-12-07")
        let store = makeStore(clock)
        store.startSession(blocks: [upper])
        store.completeFirstSet(of: "flat-dumbbell-press")

        XCTAssertEqual(store.restTimer.remainingSeconds(now: clock.now), 120)
        XCTAssertEqual(store.restTimer.label, "Flat dumbbell press, set 1")
    }

    func testChangingUnitConvertsTheRunningWorkout() {
        let store = makeStore(TestClock("2026-12-07"))
        store.startSession(blocks: [upper])
        store.completeFirstSet(of: "flat-dumbbell-press", weight: 100, reps: 8)

        store.setWeightUnit(.kg)

        XCTAssertEqual(store.session?.unit, .kg)
        XCTAssertEqual(store.sessionExercise("flat-dumbbell-press")?.sets[0].weight, 45.5)
    }

    func testChangingPhaseResizesOnlyUntouchedExercises() {
        let store = makeStore(TestClock("2026-12-07"))
        store.startSession(blocks: [forearm])
        store.completeFirstSet(of: "reverse-ez-bar-curl")

        store.setPhase(.standard, for: .forearm)

        XCTAssertEqual(store.sessionExercise("reverse-ez-bar-curl")?.sets.count, 2)
        XCTAssertEqual(store.sessionExercise("seated-barbell-wrist-curl")?.sets.count, 3)
        XCTAssertEqual(store.session?.blocks[0].phase, .standard)
    }

    func testDeletingACustomBlockCleansUpSavedWorkouts() throws {
        let store = makeStore(TestClock("2026-12-07"))
        let block = WorkoutBlock(
            id: "custom-1", name: "Calves",
            items: [Prescription(exerciseID: "leg-press", sets: 3, repMin: 10, repMax: 15, restSeconds: 60)]
        )
        try store.saveCustomBlock(block)
        let alone = try store.saveRoutine(name: "Just calves", blocks: [RoutineBlock(blockID: "custom-1")])
        let mixed = try store.saveRoutine(name: "Mixed", blocks: [upper, RoutineBlock(blockID: "custom-1")])

        store.deleteCustomBlock("custom-1")

        XCTAssertFalse(store.data.routines.contains { $0.id == alone.id })
        XCTAssertEqual(store.data.routines.first { $0.id == mixed.id }?.blocks, [upper])
    }

    func testDataSurvivesARestart() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = DataFile(url: folder.appendingPathComponent("data.json"))
        let clock = TestClock("2026-12-07")

        let first = makeStore(clock, file: file)
        first.startSession(blocks: [upper, forearm])
        first.completeFirstSet(of: "flat-dumbbell-press", weight: 55, reps: 9)

        let second = makeStore(clock, file: file)
        XCTAssertEqual(second.data, first.data)
        XCTAssertEqual(second.sessionExercise("flat-dumbbell-press")?.sets[0].weight, 55)
        XCTAssertNil(second.errorMessage)
    }

    func testAnUnreadableFileIsKeptNotOverwritten() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("data.json")
        try Data("not json".utf8).write(to: url)

        let store = makeStore(TestClock("2026-12-07"), file: DataFile(url: url))
        store.setWeightUnit(.kg)

        XCTAssertNotNil(store.errorMessage)
        let kept = try FileManager.default.contentsOfDirectory(atPath: folder.path)
            .first { $0.hasPrefix("unreadable-") }
        let keptURL = folder.appendingPathComponent(try XCTUnwrap(kept))
        XCTAssertEqual(try String(contentsOf: keptURL, encoding: .utf8), "not json")
    }

    func testTodosCarryOverAndSort() throws {
        let clock = TestClock("2026-12-07")
        let store = makeStore(clock)
        let today = store.today
        try store.saveTodo(TodoItem(day: today, text: "bonus", tier: .bonus, createdAt: clock.now))
        try store.saveTodo(TodoItem(day: today, text: "done", isDone: true, createdAt: clock.now))
        try store.saveTodo(TodoItem(day: today, text: "floor", estimatedMinutes: 900, createdAt: clock.now))

        XCTAssertEqual(store.todos(on: today).map(\.text), ["floor", "bonus", "done"])
        XCTAssertEqual(store.todos(on: today)[0].estimatedMinutes, 720)
        XCTAssertEqual(store.carryOverTodos(from: today), 2)
        XCTAssertEqual(store.todos(on: today.adding(days: 1)).count, 2)
        XCTAssertThrowsError(try store.saveTodo(TodoItem(day: today, text: "  ", createdAt: clock.now)))
    }
}
