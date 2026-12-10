import Foundation

public struct ProgramGuide: Identifiable {
    public struct Rule: Identifiable {
        public let title: String
        public let detail: String
        public var id: String { title }
    }

    public let program: Program
    public let title: String
    public let overview: String
    public let rules: [Rule]
    public let recovery: String
    public let sourceURL: String?
    public var id: String { program.rawValue }
}

/// The built-in programs, carried over from Iron Log.
public enum Catalog {
    public static let blocks: [WorkoutBlock] = [
        upperA, legsAndShoulders, upperB, forearmA, forearmB, homeUpper, homeUpperLite, homeLegs
    ]

    public static let defaultRoutines: [Routine] = [
        Routine(
            id: UUID(uuidString: "6A0F4C52-0001-4B8E-9C57-0F1E2D3C4B5A")!,
            name: "Upper A + Forearms",
            blocks: [RoutineBlock(blockID: "upper-a"), RoutineBlock(blockID: "forearm-a")]
        ),
        Routine(
            id: UUID(uuidString: "6A0F4C52-0002-4B8E-9C57-0F1E2D3C4B5A")!,
            name: "Legs & Shoulders",
            blocks: [RoutineBlock(blockID: "legs-shoulders")]
        ),
        Routine(
            id: UUID(uuidString: "6A0F4C52-0003-4B8E-9C57-0F1E2D3C4B5A")!,
            name: "Upper B + Forearms",
            blocks: [RoutineBlock(blockID: "upper-b"), RoutineBlock(blockID: "forearm-b")]
        )
    ]

    public static let guides: [ProgramGuide] = [
        ProgramGuide(
            program: .upperBody,
            title: "Upper Body Workout",
            overview: "Rotate Upper A, Legs & Shoulders, and Upper B across three sessions a week.",
            rules: [
                .init(title: "Weeks 1–2: Ramp-up", detail: "Do two working sets per exercise and leave about three reps in reserve."),
                .init(title: "Week 3 onward: Standard", detail: "Leave about two reps in reserve. When every working set reaches the top of its rep range with good form, go up by the smallest available weight increment.")
            ],
            recovery: "Rest 2–3 minutes between compound sets and 60–90 seconds between accessory sets.",
            sourceURL: nil
        ),
        ProgramGuide(
            program: .forearm,
            title: "Building Forearm Muscle Density",
            overview: "Targets the brachioradialis, flexors, extensors, and rotators. Run each session once a week, 48–72 hours apart, at the end of upper-body or pull workouts (about 15–20 minutes).",
            rules: [
                .init(title: "Weeks 1–3: Tendon ramp-up", detail: "Cap volume at 8–10 weekly sets (drop one set from every exercise) and stop about two reps short of failure so the elbow tendons adapt safely."),
                .init(title: "Week 4 onward: Double progression", detail: "Train to 0–2 reps in reserve with strict wrist alignment. Once all sets reach the top of the rep range cleanly, add 2.5–5 lb (barbell) or 2.5 lb (dumbbells) and rebuild from the bottom of the range."),
                .init(title: "Optional: Short finishers four times a week", detail: "10-minute A/B/A/B finishers: two sets on curls and wrist curls, one or two on rotations and behind-the-back curls.")
            ],
            recovery: "Pair progressive loading with 1.6–2.2 g protein per kg per day and maintenance calories or a small surplus. Measure each forearm cold and unflexed, 1–2 inches below the elbow crease, every four weeks.",
            sourceURL: "https://share.gemini.google/1Dz5cCBUPAYe"
        )
    ]

    // MARK: - Blocks

    private static let upperA = WorkoutBlock(
        id: "upper-a", name: "Upper A", focus: "Chest, back, side delts, triceps", program: .upperBody,
        items: [
            compound("flat-dumbbell-press", sets: 3, reps: 6...10),
            compound("chest-supported-row", sets: 3, reps: 8...12),
            compound("lat-pulldown", sets: 2, reps: 8...12),
            compound("incline-dumbbell-press", sets: 2, reps: 8...12),
            accessory("dumbbell-lateral-raise", sets: 2, reps: 12...20),
            accessory("rope-triceps-pressdown", sets: 2, reps: 10...15)
        ]
    )

    private static let legsAndShoulders = WorkoutBlock(
        id: "legs-shoulders", name: "Legs & Shoulders", focus: "Quads, hamstrings, glutes, delts, obliques",
        program: .upperBody,
        items: [
            compound("leg-press", sets: 3, reps: 8...12),
            compound("dumbbell-romanian-deadlift", sets: 3, reps: 8...12),
            compound("seated-dumbbell-shoulder-press", sets: 3, reps: 8...12),
            accessory("seated-leg-curl", sets: 2, reps: 10...15),
            accessory("dumbbell-lateral-raise", sets: 2, reps: 12...20),
            accessory("side-plank", sets: 2, reps: 20...40)
        ]
    )

    private static let upperB = WorkoutBlock(
        id: "upper-b", name: "Upper B", focus: "Upper chest, lats, mid back, rear delts, biceps",
        program: .upperBody,
        items: [
            compound("incline-dumbbell-press", sets: 3, reps: 8...12),
            compound("neutral-grip-lat-pulldown", sets: 3, reps: 8...12),
            compound("seated-cable-row", sets: 2, reps: 8...12),
            compound("machine-chest-press", sets: 2, reps: 10...15),
            accessory("reverse-pec-deck", sets: 2, reps: 12...20),
            accessory("cable-curl", sets: 2, reps: 10...15, isOptional: true)
        ]
    )

    private static let forearmA = WorkoutBlock(
        id: "forearm-a", name: "Forearm A: Width & Flexors", shortName: "Forearm A",
        focus: "Brachioradialis, wrist flexors, rotators", program: .forearm,
        items: [
            forearm("reverse-ez-bar-curl", sets: 3, rampUp: 2, reps: 8...12, rest: 90),
            forearm("seated-barbell-wrist-curl", sets: 3, rampUp: 2, reps: 12...15, rest: 60),
            forearm("dumbbell-forearm-rotation", sets: 2, rampUp: 1, reps: 12...15, rest: 60)
        ]
    )

    private static let forearmB = WorkoutBlock(
        id: "forearm-b", name: "Forearm B: Thickness & Extensors", shortName: "Forearm B",
        focus: "Brachialis, extensors, flexors", program: .forearm,
        items: [
            forearm("dumbbell-hammer-curl", sets: 3, rampUp: 2, reps: 8...12, rest: 90),
            forearm("seated-reverse-wrist-curl", sets: 3, rampUp: 2, reps: 12...20, rest: 60),
            forearm("behind-the-back-wrist-curl", sets: 2, rampUp: 1, reps: 12...15, rest: 60)
        ]
    )

    /// An upper-body day at home with only dumbbells and an adjustable bench. It is in the home
    /// program, not "upper body", so it stays out of that program's weekly set target and ramp-up weeks.
    private static let homeUpper = WorkoutBlock(
        id: "home-upper", name: "Home Upper: Dumbbells & Bench", shortName: "Home Upper",
        focus: "Upper chest, back, shoulders, arms. Dumbbells and an adjustable bench", program: .home,
        items: [
            compound("incline-dumbbell-press", sets: 3, reps: 6...10),
            compound("chest-supported-row", sets: 3, reps: 8...12),
            compound("flat-dumbbell-press", sets: 2, reps: 8...12),
            compound("one-arm-dumbbell-row", sets: 2, reps: 8...12),
            compound("seated-dumbbell-shoulder-press", sets: 2, reps: 8...12),
            accessory("dumbbell-lateral-raise", sets: 2, reps: 12...20),
            accessory("overhead-dumbbell-triceps-extension", sets: 2, reps: 10...15),
            accessory("incline-dumbbell-curl", sets: 2, reps: 10...15)
        ]
    )

    /// Half of Home Upper for easing back in or a second session in a week: four of its eight lifts
    /// (two presses, a row, a curl) at two sets each, 8 sets against 18.
    private static let homeUpperLite = WorkoutBlock(
        id: "home-upper-lite", name: "Home Upper Lite: Half the Lifts", shortName: "Home Lite",
        focus: "About half of Home Upper: chest, back, shoulders, biceps. Dumbbells and an adjustable bench",
        program: .home,
        items: [
            compound("incline-dumbbell-press", sets: 2, reps: 8...12),
            compound("chest-supported-row", sets: 2, reps: 8...12),
            compound("seated-dumbbell-shoulder-press", sets: 2, reps: 8...12),
            accessory("incline-dumbbell-curl", sets: 2, reps: 10...15)
        ]
    )

    /// A leg day at home, as long as Home Lite: four lifts at two sets each (8 sets), with a hex bar,
    /// dumbbells and a flat bench. A squat pattern, two hinges (one hip-and-knee, one hamstring-first) and calves.
    private static let homeLegs = WorkoutBlock(
        id: "home-legs", name: "Home Legs: Hex Bar & Dumbbells", shortName: "Home Legs",
        focus: "Quads, glutes, hamstrings, calves. Hex bar, dumbbells and a bench", program: .home,
        items: [
            compound("hex-bar-deadlift", sets: 2, reps: 6...10),
            compound("dumbbell-bulgarian-split-squat", sets: 2, reps: 8...12),
            compound("dumbbell-romanian-deadlift", sets: 2, reps: 8...12),
            accessory("hex-bar-calf-raise", sets: 2, reps: 10...15)
        ]
    )

    private static func compound(_ id: String, sets: Int, reps: ClosedRange<Int>) -> Prescription {
        Prescription(exerciseID: id, sets: sets, repMin: reps.lowerBound, repMax: reps.upperBound, restSeconds: 120)
    }

    private static func accessory(_ id: String, sets: Int, reps: ClosedRange<Int>, isOptional: Bool = false) -> Prescription {
        Prescription(
            exerciseID: id, sets: sets, repMin: reps.lowerBound, repMax: reps.upperBound,
            restSeconds: 75, isOptional: isOptional
        )
    }

    private static func forearm(_ id: String, sets: Int, rampUp: Int, reps: ClosedRange<Int>, rest: Int) -> Prescription {
        Prescription(
            exerciseID: id, sets: sets, repMin: reps.lowerBound, repMax: reps.upperBound,
            restSeconds: rest, rampUpSets: rampUp, finisherSets: rampUp
        )
    }
}
