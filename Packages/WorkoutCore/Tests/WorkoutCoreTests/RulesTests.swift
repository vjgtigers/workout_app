import XCTest
@testable import WorkoutCore

final class RulesTests: XCTestCase {
    private func log(
        on text: String, blocks: [String], exercise: String = "flat-dumbbell-press", reps: Int = 10,
        createdAt: Date? = nil
    ) -> WorkoutLog {
        WorkoutLog(
            day: day(text), name: blocks.joined(), blockIDs: blocks, unit: .lb,
            exercises: [LoggedExercise(
                exerciseID: exercise, name: exercise, blockID: blocks.first,
                sets: [LoggedSet(weight: 50, reps: reps), LoggedSet(weight: 55, reps: reps - 1)]
            )],
            createdAt: createdAt ?? noon(text)
        )
    }

    private func data(logs: [WorkoutLog]) -> AppData {
        var data = AppData()
        data.logs = logs
        data.sortRecords()
        return data
    }

    // MARK: - Days

    func testDayParsingAndArithmetic() {
        XCTAssertNil(Day("2026-02-30"))
        XCTAssertNil(Day("2026-2-03"))
        XCTAssertNil(Day("yesterday"))
        XCTAssertEqual(day("2026-12-31").adding(days: 1).description, "2027-01-01")
        XCTAssertEqual(day("2026-12-07").weekday, 2, "a Monday")
        XCTAssertEqual(day("2026-12-13").startOfWeek, day("2026-12-07"), "Sunday belongs to the week before")
        XCTAssertEqual(day("2026-12-07").days(until: day("2026-12-21")), 14)
        XCTAssertEqual(Day(noon("2026-12-08"), timeZone: utc), day("2026-12-08"))
    }

    func testDayEncodesAsText() throws {
        let encoded = try JSONEncoder().encode([day("2026-01-05")])
        XCTAssertEqual(String(decoding: encoded, as: UTF8.self), "[\"2026-01-05\"]")
        XCTAssertEqual(try JSONDecoder().decode([Day].self, from: encoded), [day("2026-01-05")])
    }

    // MARK: - Phases

    func testAutomaticPhasesEndAfterEachProgramsRampUp() {
        let history = data(logs: [log(on: "2026-11-02", blocks: ["upper-a", "forearm-a"])])
        let library = Library(data: history)
        func phase(_ program: Program, _ text: String) -> TrainingPhase {
            Training.phase(for: program, on: day(text), data: history, library: library)
        }

        XCTAssertEqual(phase(.upperBody, "2026-11-15"), .rampUp)
        XCTAssertEqual(phase(.upperBody, "2026-11-16"), .standard)
        XCTAssertEqual(phase(.forearm, "2026-11-22"), .rampUp)
        XCTAssertEqual(phase(.forearm, "2026-11-23"), .standard)
        XCTAssertEqual(phase(.custom, "2026-11-03"), .standard)
    }

    func testManualPhaseWinsAndFinisherIsForearmOnly() {
        var history = AppData()
        history.settings.upperBodyPhase = .finisher
        history.settings.forearmPhase = .finisher
        let library = Library(data: history)

        XCTAssertEqual(Training.phase(for: .upperBody, on: day("2026-12-01"), data: history, library: library), .standard)
        XCTAssertEqual(Training.phase(for: .forearm, on: day("2026-12-01"), data: history, library: library), .finisher)
    }

    func testRampUpSetCountsMatchIronLog() {
        let library = Library(data: AppData())
        func total(_ blockID: String, _ phase: TrainingPhase) -> Int {
            library.block(blockID)!.items.reduce(0) { $0 + Training.setCount($1, phase: phase) }
        }

        XCTAssertEqual(total("forearm-a", .rampUp) + total("forearm-b", .rampUp), 10)
        XCTAssertEqual(total("forearm-a", .standard) + total("forearm-b", .standard), 16)
        XCTAssertEqual(total("upper-a", .rampUp), 12)
        XCTAssertEqual(total("upper-a", .standard), 14)
        // 14 + 15 + 12 across the three upper days; the optional curl is not counted.
        XCTAssertEqual(Training.weeklyTarget(for: .upperBody, phase: .standard, library: library), "41")
    }

    // MARK: - Progression

    func testReadyToProgressNeedsEverySetAtTheTopOfTheRange() {
        let library = Library(data: AppData())
        let prescription = library.block("upper-a")!.items[0]
        let exercise = library.exercise(prescription.exerciseID)!
        var sets = [SetEntry(reps: 10, isDone: true), SetEntry(reps: 10, isDone: true)]

        XCTAssertTrue(Training.isReadyToProgress(prescription, exercise: exercise, sets: sets, phase: .standard))
        XCTAssertFalse(Training.isReadyToProgress(prescription, exercise: exercise, sets: sets, phase: .rampUp))
        sets[1].reps = 9
        XCTAssertFalse(Training.isReadyToProgress(prescription, exercise: exercise, sets: sets, phase: .standard))
    }

    func testHistoryConvertsUnitsAndRunsOldestFirst() {
        let logs = data(logs: [log(on: "2026-11-02", blocks: ["upper-a"]), log(on: "2026-11-09", blocks: ["upper-a"], reps: 12)]).logs

        let points = Training.progress(of: "flat-dumbbell-press", in: logs, unit: .kg)

        XCTAssertEqual(points.map(\.day), [day("2026-11-02"), day("2026-11-09")])
        XCTAssertEqual(points[0].topValue, 25)
        XCTAssertEqual(points[1].totalReps, 23)
        XCTAssertEqual(Training.lastPerformance(of: "flat-dumbbell-press", in: logs)?.day, day("2026-11-09"))
    }

    func testBestSetIsTheHighestWeightTimesRepsNotTheHeaviestWeight() {
        func session(_ text: String, unit: WeightUnit = .lb, timed: Bool = false, sets: [LoggedSet]) -> WorkoutLog {
            WorkoutLog(
                day: day(text), name: "x", blockIDs: ["b"], unit: unit,
                exercises: [LoggedExercise(exerciseID: "x", name: "x", isTimed: timed, blockID: "b", sets: sets)],
                createdAt: noon(text)
            )
        }
        func best(_ logs: [WorkoutLog]) -> (day: Day, set: BestSet)? {
            Training.bestSet(in: Training.progress(of: "x", in: logs.reversed(), unit: .lb))
        }

        // 100 x 10 = 1000 beats the heavier 135 x 5 = 675.
        let first = session("2026-11-02", sets: [
            LoggedSet(weight: 135, reps: 5), LoggedSet(weight: 100, reps: 10), LoggedSet(weight: 80, reps: 8)
        ])
        XCTAssertEqual(best([first])?.set, BestSet(weight: 100, reps: 10))
        XCTAssertEqual(Training.progress(of: "x", in: [first], unit: .lb)[0].topValue, 135, "the chart still shows the top weight")

        // A set that was not finished never counts, however big its numbers are.
        let unfinished = session("2026-11-03", sets: [LoggedSet(weight: 200, reps: 20, isDone: false), LoggedSet(weight: 50, reps: 5)])
        XCTAssertEqual(best([unfinished])?.set, BestSet(weight: 50, reps: 5))

        // Kilograms are converted first: 60 kg is 132.5 lb, and 132.5 x 8 = 1060 beats 1000.
        let metric = session("2026-11-09", unit: .kg, sets: [LoggedSet(weight: 60, reps: 8)])
        XCTAssertEqual(best([first, metric])?.set, BestSet(weight: 132.5, reps: 8))
        XCTAssertEqual(best([first, metric])?.day, day("2026-11-09"))

        // The same score goes to the heavier set: 125 x 8 and 100 x 10 are both 1000.
        let heavier = session("2026-11-16", sets: [LoggedSet(weight: 125, reps: 8)])
        XCTAssertEqual(best([first, heavier])?.set, BestSet(weight: 125, reps: 8))
        // ...and an exact repeat goes to the newer session.
        let repeated = session("2026-11-23", sets: [LoggedSet(weight: 125, reps: 8)])
        XCTAssertEqual(best([first, heavier, repeated])?.day, day("2026-11-23"))

        // No weight at all, such as push-ups: the most reps wins.
        let bodyweight = session("2026-11-30", sets: [LoggedSet(reps: 12), LoggedSet(reps: 15), LoggedSet(weight: 0, reps: 9)])
        XCTAssertEqual(best([bodyweight])?.set, BestSet(weight: 0, reps: 15))

        // Timed holds keep using the longest hold, and sessions with no reps have no best set.
        XCTAssertNil(best([session("2026-12-01", timed: true, sets: [LoggedSet(reps: 45)])]))
        XCTAssertNil(best([session("2026-12-02", sets: [LoggedSet(weight: 50)])]))
        XCTAssertNil(best([]))
    }

    func testWeeklySetsCountOnlyThatProgramAndWeek() {
        let history = data(logs: [
            log(on: "2026-11-29", blocks: ["upper-a"]),
            log(on: "2026-11-30", blocks: ["upper-a"]),
            log(on: "2026-12-02", blocks: ["forearm-a"], exercise: "reverse-ez-bar-curl")
        ])
        let library = Library(data: history)

        XCTAssertEqual(Training.weeklySets(for: .upperBody, containing: day("2026-12-03"), logs: history.logs, library: library), 2)
        let muscles = MuscleLoad.weeklySets(containing: day("2026-12-03"), logs: history.logs, library: library)
        XCTAssertEqual(muscles[.lowerChest], 2)
        XCTAssertEqual(muscles[.triceps], 1)
        XCTAssertEqual(muscles[.brachioradialis], 2)
        XCTAssertEqual(MuscleLoad.normalized(muscles)[.triceps], 0.5)
    }

    // MARK: - Schedule and suggestions

    func testRotationFollowsMondayWednesdayFriday() {
        var schedule = AppData().schedule
        schedule.startDay = day("2026-12-07")
        let names = Catalog.defaultRoutines.map(\.name)

        let entries = Planning.rotationEntries(schedule, routines: Catalog.defaultRoutines, from: day("2026-12-07"), count: 4)
        XCTAssertEqual(entries.map(\.day.description), ["2026-12-07", "2026-12-09", "2026-12-11", "2026-12-14"])
        XCTAssertEqual(entries.map(\.title), [names[0], names[1], names[2], names[0]])

        let later = Planning.rotationEntries(schedule, routines: Catalog.defaultRoutines, from: day("2026-12-22"), count: 1)
        XCTAssertEqual(later.map(\.day.description), ["2026-12-23"])
        XCTAssertEqual(later.first?.title, names[1])
    }

    func testRotationStartingMidweekBeginsWithTheFirstWorkout() {
        var schedule = AppData().schedule
        schedule.startDay = day("2026-12-09")

        let entries = Planning.rotationEntries(schedule, routines: Catalog.defaultRoutines, from: day("2026-12-16"), count: 2)

        XCTAssertEqual(entries.map(\.day.description), ["2026-12-16", "2026-12-18"])
        XCTAssertEqual(entries.map(\.title), [Catalog.defaultRoutines[0].name, Catalog.defaultRoutines[1].name])
    }

    private func suggestion(_ history: AppData, on now: Date) -> Suggestion {
        Planning.suggestion(data: history, library: Library(data: history), now: now, timeZone: utc)
    }

    func testSuggestionPairsForearmsWithUpperDays() {
        XCTAssertEqual(suggestion(AppData(), on: noon("2026-12-07")).blocks.map(\.blockID), ["upper-a", "forearm-a"])

        let afterUpperA = data(logs: [log(on: "2026-12-07", blocks: ["upper-a", "forearm-a"])])
        XCTAssertEqual(suggestion(afterUpperA, on: noon("2026-12-09")).blocks.map(\.blockID), ["legs-shoulders"])

        let afterLegs = data(logs: afterUpperA.logs + [log(on: "2026-12-09", blocks: ["legs-shoulders"])])
        XCTAssertEqual(suggestion(afterLegs, on: noon("2026-12-11")).blocks.map(\.blockID), ["upper-b", "forearm-b"])
    }

    func testSuggestionHoldsForearmsWhileTheyRecover() {
        let history = data(logs: [log(on: "2026-12-07", blocks: ["forearm-a"], exercise: "reverse-ez-bar-curl")])

        let result = suggestion(history, on: noon("2026-12-08"))

        XCTAssertEqual(result.blocks.map(\.blockID), ["upper-a"])
        XCTAssertEqual(result.recoveries.map(\.program), [.forearm])
        XCTAssertEqual(result.recoveries.first?.readyAt, noon("2026-12-09"))
    }

    func testScheduledWorkoutIsSuggestedUntilItIsLogged() throws {
        let clock = TestClock("2026-12-07")
        let store = makeStore(clock)
        store.setSchedule(TrainingSchedule(startDay: store.today, rotation: Catalog.defaultRoutines.map(\.id)))

        let first = store.suggestion
        XCTAssertEqual(first.title, "Upper A + Forearms")
        XCTAssertNotNil(first.scheduledID)

        store.startSession(blocks: first.blocks, routineID: first.routineID, scheduledID: first.scheduledID)
        store.completeFirstSet(of: "flat-dumbbell-press")
        try store.finishSession(durationMinutes: 30)

        XCTAssertNil(store.suggestion.scheduledID)
        let entry = try XCTUnwrap(Planning.upcoming(data: store.data, from: store.today, count: 1).first)
        XCTAssertTrue(Planning.isCompleted(entry, logs: store.data.logs))
    }

    // MARK: - Rest timer

    func testRestTimerPausesExtendsAndFinishes() {
        let start = noon("2026-12-07")
        var timer = RestTimer()
        XCTAssertFalse(timer.isActive)

        timer.start(seconds: 90, label: "Curl", now: start)
        XCTAssertEqual(timer.remainingSeconds(now: start.addingTimeInterval(30.5)), 60)

        timer.pause(now: start.addingTimeInterval(30))
        XCTAssertEqual(timer.remainingSeconds(now: start.addingTimeInterval(500)), 60)
        timer.extend(seconds: 15, now: start.addingTimeInterval(500))
        timer.resume(now: start.addingTimeInterval(500))
        XCTAssertEqual(timer.remainingSeconds(now: start.addingTimeInterval(500)), 75)

        XCTAssertEqual(timer.remainingSeconds(now: start.addingTimeInterval(1_000)), 0)
        timer.extend(seconds: 15, now: start.addingTimeInterval(1_000))
        XCTAssertEqual(timer.remainingSeconds(now: start.addingTimeInterval(1_000)), 15)
        timer.stop()
        XCTAssertFalse(timer.isActive)
    }

    // MARK: - Catalog

    func testCatalogReferencesAreComplete() {
        let library = Library(data: AppData())
        XCTAssertEqual(Set(Catalog.exercises.map(\.id)).count, Catalog.exercises.count)
        for block in Catalog.blocks {
            for item in block.items {
                XCTAssertNotNil(library.exercise(item.exerciseID), "\(block.id) uses an unknown exercise")
            }
        }
        for exercise in Catalog.exercises {
            XCTAssertFalse(exercise.primaryMuscles.isEmpty, "\(exercise.id) highlights nothing")
            XCTAssertTrue(Set(exercise.primaryMuscles).isDisjoint(with: exercise.secondaryMuscles), exercise.id)
        }
        for routine in Catalog.defaultRoutines {
            XCTAssertTrue(routine.blocks.allSatisfy { library.block($0.blockID) != nil }, routine.name)
        }
    }

    func testLaunchAdWaitsForTheAdFreeWeeksAndNeverShowsMidWorkout() {
        XCTAssertFalse(AdRules.allowsLaunchAd(data: AppData(), today: day("2026-12-09")), "nothing logged yet")

        // The oldest workout starts the count, not the newest.
        var saved = data(logs: [log(on: "2026-11-11", blocks: ["upper-a"]), log(on: "2026-12-01", blocks: ["upper-b"])])
        let due = day("2026-11-11").adding(days: AdRules.adFreeWeeks * 7)
        XCTAssertFalse(AdRules.allowsLaunchAd(data: saved, today: due.adding(days: -1)))
        XCTAssertTrue(AdRules.allowsLaunchAd(data: saved, today: due))

        saved.activeSession = ActiveSession(startedAt: noon("2026-12-30"), day: day("2026-12-30"), unit: .lb, blocks: [])
        XCTAssertFalse(AdRules.allowsLaunchAd(data: saved, today: day("2026-12-30")), "a workout is in progress")
    }

    func testRatingIsAskedAfterAFewWorkoutsAndOncePerVersion() {
        let enough = ReviewRules.workoutsBeforeAsking
        XCTAssertFalse(ReviewRules.shouldAsk(workoutsLogged: enough - 1, lastAskedVersion: nil, currentVersion: "1.0"))
        XCTAssertTrue(ReviewRules.shouldAsk(workoutsLogged: enough, lastAskedVersion: nil, currentVersion: "1.0"))
        XCTAssertFalse(ReviewRules.shouldAsk(workoutsLogged: enough + 5, lastAskedVersion: "1.0", currentVersion: "1.0"))
        XCTAssertTrue(ReviewRules.shouldAsk(workoutsLogged: enough + 5, lastAskedVersion: "1.0", currentVersion: "1.1"))
    }

    func testRecapAddsUpTheWorkoutAndComparesWithTheLastSameWorkout() {
        // Each helper log has 50 lb × reps and 55 lb × (reps - 1).
        let older = log(on: "2026-11-25", blocks: ["upper-a"], reps: 10)
        let other = log(on: "2026-12-04", blocks: ["upper-b"], reps: 12)
        let last = log(on: "2026-12-02", blocks: ["upper-a"], reps: 8)
        var today = log(on: "2026-12-09", blocks: ["upper-a"], reps: 10)
        today.exercises[0].sets.append(LoggedSet(weight: 60, reps: 5, isDone: false))
        let history = [today, other, last, older]

        let recap = WorkoutRecap(log: today, history: history)
        XCTAssertEqual(recap.exerciseCount, 1)
        XCTAssertEqual(recap.setCount, 2, "an unfinished set does not count")
        XCTAssertEqual(recap.volume, 50 * 10 + 55 * 9)
        XCTAssertEqual(recap.reps, 19)
        // The newest earlier workout with the same blocks, not the newest workout of any kind.
        XCTAssertEqual(recap.previousDay, day("2026-12-02"))
        // 995 against 50 × 8 + 55 × 7 = 785 is 26.75% more.
        XCTAssertEqual(recap.changes.map(\.text), ["27% more volume", "Same number of sets"])
        XCTAssertEqual(recap.changes.map(\.direction), [.up, .same])

        let first = WorkoutRecap(log: older, history: history)
        XCTAssertNil(first.previousDay, "nothing earlier to compare with")
        XCTAssertTrue(first.changes.isEmpty)

        // A workout in kilograms is compared with one in pounds after converting it.
        var metric = log(on: "2026-12-16", blocks: ["upper-a"], reps: 8)
        metric.unit = .kg
        metric.exercises[0].sets = [LoggedSet(weight: 20, reps: 8)]
        let lighter = WorkoutRecap(log: metric, history: history + [metric])
        XCTAssertEqual(lighter.previousDay, day("2026-12-09"))
        XCTAssertEqual(lighter.changes.map(\.text), ["65% less volume", "1 fewer set"])
        XCTAssertEqual(lighter.changes.map(\.direction), [.down, .down])

        // Without any weight, reps are compared instead of volume.
        var bodyweight = log(on: "2026-12-10", blocks: ["home-upper"], reps: 15)
        bodyweight.exercises[0].sets = [LoggedSet(reps: 15), LoggedSet(reps: 12), LoggedSet(reps: 10)]
        var earlier = log(on: "2026-12-03", blocks: ["home-upper"], reps: 15)
        earlier.exercises[0].sets = [LoggedSet(reps: 12), LoggedSet(reps: 12)]
        let push = WorkoutRecap(log: bodyweight, history: [bodyweight, earlier])
        XCTAssertEqual(push.volume, 0)
        XCTAssertEqual(push.changes.map(\.text), ["13 more reps", "1 more set"])
    }

    func testHomeUpperBlockCoversTheUpperBodyAndLeavesTheGymProgramAlone() throws {
        let library = Library(data: AppData())
        let block = try XCTUnwrap(library.block("home-upper"))

        XCTAssertEqual(block.program, .home, "its sets must not count toward the upper-body weekly target")
        XCTAssertEqual(library.blocks(in: .home).map(\.id), ["home-upper", "home-upper-lite", "home-legs"])
        XCTAssertFalse(library.blocks(in: .custom).contains { $0.id == "home-upper" })
        // Home has no ramp-up weeks, and its reps-in-reserve hint is the standard upper-body one.
        XCTAssertEqual(Training.phase(for: .home, on: Day("2026-12-09")!, data: AppData(), library: library), .standard)
        XCTAssertEqual(Training.targetRIR(for: .home, phase: .standard), "2")
        // Home is listed before Custom, whose section ends with the "New block" link.
        let order = Program.allCases
        XCTAssertLessThan(try XCTUnwrap(order.firstIndex(of: .home)), try XCTUnwrap(order.firstIndex(of: .custom)))
        let trained = Set(library.exercises(in: block).flatMap(\.primaryMuscles))
        let upperBody: [Muscle] = [
            .upperChest, .lowerChest, .lats, .rhomboids, .middleTraps,
            .frontDeltoid, .sideDeltoid, .triceps, .biceps
        ]
        for muscle in upperBody {
            XCTAssertTrue(trained.contains(muscle), "\(muscle) is not a main muscle of the home block")
        }
        XCTAssertEqual(Training.weeklyTarget(for: .upperBody, phase: .standard, library: library), "41")
    }

    func testHomeUpperLiteIsAboutHalfOfHomeUpper() throws {
        let library = Library(data: AppData())
        let full = try XCTUnwrap(library.block("home-upper"))
        let lite = try XCTUnwrap(library.block("home-upper-lite"))

        XCTAssertEqual(lite.program, .home)
        XCTAssertEqual(lite.items.count * 2, full.items.count, "half the lifts")
        XCTAssertTrue(Set(lite.items.map(\.exerciseID)).isSubset(of: Set(full.items.map(\.exerciseID))))
        let liteSets = lite.items.reduce(0) { $0 + $1.sets }
        let fullSets = full.items.reduce(0) { $0 + $1.sets }
        XCTAssertLessThanOrEqual(liteSets * 100 / fullSets, 55, "about half the sets or fewer")
        XCTAssertGreaterThanOrEqual(liteSets * 100 / fullSets, 40)
        // Still a whole upper body: a press, a row and a shoulder movement are all in it.
        let trained = Set(library.exercises(in: lite).flatMap(\.primaryMuscles))
        for muscle: Muscle in [.upperChest, .lats, .rhomboids, .frontDeltoid, .sideDeltoid, .biceps] {
            XCTAssertTrue(trained.contains(muscle), "\(muscle) is dropped from the lite block")
        }
    }

    func testHomeLegsIsAsLongAsHomeLiteAndWorksTheWholeLeg() throws {
        let library = Library(data: AppData())
        let legs = try XCTUnwrap(library.block("home-legs"))
        let lite = try XCTUnwrap(library.block("home-upper-lite"))

        XCTAssertEqual(legs.program, .home, "it must not count toward the gym program's weekly target")
        XCTAssertEqual(legs.items.count, lite.items.count, "as many lifts as Home Lite")
        XCTAssertEqual(legs.items.reduce(0) { $0 + $1.sets }, lite.items.reduce(0) { $0 + $1.sets }, "as many sets")
        let trained = Set(library.exercises(in: legs).flatMap(\.primaryMuscles))
        for muscle: Muscle in [.quadriceps, .gluteusMaximus, .hamstrings, .gastrocnemius] {
            XCTAssertTrue(trained.contains(muscle), "\(muscle) is not a main muscle of the legs block")
        }
        // The Romanian deadlift is the gym block's exercise, so its history and progress carry over.
        XCTAssertTrue(legs.items.contains { $0.exerciseID == "dumbbell-romanian-deadlift" })
        XCTAssertEqual(try XCTUnwrap(library.exercise("dumbbell-bulgarian-split-squat")).isPerSide, true)
        XCTAssertEqual(Training.weeklyTarget(for: .upperBody, phase: .standard, library: library), "41")
    }

    func testEveryMuscleIsInTheModelMap() throws {
        struct MuscleMap: Decodable { let muscles: [String: [String]] }
        let url = repositoryRoot.appendingPathComponent("tools/muscle_map.json")
        let map = try JSONDecoder().decode(MuscleMap.self, from: Data(contentsOf: url))

        XCTAssertEqual(Set(map.muscles.keys), Set(Muscle.allCases.map(\.rawValue)))
    }
}
