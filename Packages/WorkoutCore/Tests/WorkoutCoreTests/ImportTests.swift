import XCTest
@testable import WorkoutCore

final class ImportTests: XCTestCase {
    /// Synthetic data in the shape of Iron Log's "Export JSON".
    private let export = Data("""
    {
      "version": 1,
      "settings": {"unit": "kg", "measurementUnit": "cm", "phase": "standard", "activePlanId": "forearm-density"},
      "plans": [
        {"id": "forearm-density", "name": "Forearms", "sessions": []},
        {"id": "arms", "name": "Arms", "sessions": [{
          "id": "day-1", "name": "Day 1", "shortName": "Day 1",
          "exercises": [{"id": "skull-crusher", "name": "Skull crusher", "setsStandard": 4,
                         "repMin": 8, "repMax": 10, "restSec": 90, "guideUrl": ""}]
        }]}
      ],
      "upperBody": {"phase": "auto", "scheduleStartDate": "2026-11-02"},
      "logs": [
        {"id": "11111111-1111-4111-8111-111111111111", "date": "2026-11-02", "planId": "forearm-density",
         "sessionId": "session-b", "sessionName": "Session B", "mode": "ramp_up", "unit": "lb",
         "durationMin": 18, "notes": "good", "createdAt": "2026-11-02T18:00:00.123Z",
         "exercises": [{"exerciseId": "dumbbell-hammer-curl", "name": "Dumbbell Hammer Curl",
                        "sets": [{"weight": "25", "reps": "10", "rir": "", "done": true}]}]},
        {"id": "22222222-2222-4222-8222-222222222222", "date": "2026-11-04", "planId": "workout-planner",
         "sessionId": "upper-body-upper-a-2026-11-04", "sessionName": "Upper A", "unit": "lb",
         "durationMin": null, "createdAt": "2026-11-04T18:00:00Z",
         "exercises": [{"exerciseId": "Flat dumbbell press", "name": "Flat dumbbell press",
                        "sets": [{"weight": 60, "reps": 8, "rir": 3, "done": true}]}]},
        {"id": "not-a-uuid", "date": "2026-11-05", "planId": "arms", "sessionId": "day-1",
         "sessionName": "Day 1", "unit": "lb", "createdAt": "2026-11-05T18:00:00Z",
         "exercises": [{"exerciseId": "skull-crusher", "name": "Skull crusher",
                        "sets": [{"weight": 40, "reps": 9, "rir": null, "done": false}]}]}
      ],
      "measurements": [{"id": "33333333-3333-4333-8333-333333333333", "date": "2026-11-02",
        "left": 29.5, "right": 30, "unit": "cm", "bodyWeight": null, "dailyProteinG": 140,
        "createdAt": "2026-11-02T08:00:00Z"}],
      "todos": [{"id": "44444444-4444-4444-8444-444444444444", "date": "2026-11-03", "text": "Stretch",
        "category": "Health", "tier": "bonus", "estimatedMin": 10, "done": false,
        "createdAt": "2026-11-02T08:00:00Z"}]
    }
    """.utf8)

    func testImportBringsEverythingAcross() throws {
        let store = makeStore(TestClock("2026-12-07"))

        let message = try store.importData(export)

        XCTAssertEqual(message, "Added 3 workouts, 1 measurements and 1 custom blocks.")
        XCTAssertEqual(store.data.logs.map(\.day.description), ["2026-11-05", "2026-11-04", "2026-11-02"])
        XCTAssertEqual(store.data.logs.map(\.blockIDs), [["ironlog-arms-day-1"], ["upper-a"], ["forearm-b"]])
        XCTAssertEqual(store.data.logs[1].exercises[0].exerciseID, "flat-dumbbell-press")
        XCTAssertEqual(store.data.logs[2].exercises[0].sets[0], LoggedSet(weight: 25, reps: 10))
        XCTAssertEqual(store.library.exercise("skull-crusher")?.name, "Skull crusher")
        XCTAssertEqual(store.library.block("ironlog-arms-day-1")?.items.first?.sets, 4)
        XCTAssertEqual(store.data.measurements[0].proteinGrams, 140)
        // The export still contains to-dos; they are not brought across now that the app has none.
        XCTAssertTrue(store.data.todos.isEmpty)
        XCTAssertEqual(store.data.settings.weightUnit, .kg)
        XCTAssertEqual(store.data.settings.lengthUnit, .centimeters)
        XCTAssertEqual(store.data.settings.forearmPhase, .standard)
        XCTAssertEqual(store.data.schedule.startDay, day("2026-11-02"))
    }

    func testImportingTwiceAddsNothing() throws {
        let store = makeStore(TestClock("2026-12-07"))
        try store.importData(export)
        let first = store.data

        let message = try store.importData(export)

        XCTAssertEqual(message, "Added 0 workouts, 0 measurements and 0 custom blocks.")
        XCTAssertEqual(store.data, first)
    }

    func testImportKeepsExistingWorkouts() throws {
        let store = makeStore(TestClock("2026-12-07"))
        store.startSession(blocks: [RoutineBlock(blockID: "upper-b")])
        store.completeFirstSet(of: "machine-chest-press")
        try store.finishSession(durationMinutes: 20)

        try store.importData(export)

        XCTAssertEqual(store.data.logs.count, 4)
    }

    func testBackupRoundTripReplacesData() throws {
        let clock = TestClock("2026-12-07")
        let source = makeStore(clock)
        try source.importData(export)
        let backup = try source.exportData()

        let target = makeStore(clock)
        XCTAssertTrue(WorkoutStore.isBackup(backup))
        XCTAssertFalse(WorkoutStore.isBackup(export))
        XCTAssertEqual(try target.importData(backup), "Backup restored.")
        XCTAssertEqual(target.data, source.data)
    }

    func testUnrelatedFilesAreRejectedWithoutChanges() {
        let store = makeStore(TestClock("2026-12-07"))
        let before = store.data

        for bytes in [Data("hello".utf8), Data("{\"logs\": []}".utf8)] {
            XCTAssertThrowsError(try store.importData(bytes)) {
                XCTAssertEqual($0 as? ImportError, .unrecognizedFile)
            }
        }
        XCTAssertEqual(store.data, before)
    }
}
