import Foundation

// MARK: - Units

public enum WeightUnit: String, Codable, CaseIterable, Identifiable {
    case lb, kg

    public var id: String { rawValue }

    private static let poundsPerKilogram = 2.2046226218

    /// Converts and rounds to the nearest half unit so converted loads stay readable.
    public static func convert(_ value: Double, from source: WeightUnit, to target: WeightUnit) -> Double {
        guard source != target else { return value }
        let converted = source == .kg ? value * poundsPerKilogram : value / poundsPerKilogram
        return (converted * 2).rounded() / 2
    }
}

public enum LengthUnit: String, Codable, CaseIterable, Identifiable {
    case inches = "in"
    case centimeters = "cm"

    public var id: String { rawValue }
}

// MARK: - Exercises and workouts

public struct Exercise: Codable, Hashable, Identifiable {
    public var id: String
    public var name: String
    /// Timed exercises record seconds in place of reps.
    public var isTimed: Bool
    public var isPerSide: Bool
    public var cue: String
    public var steps: [String]
    public var guideURL: String?
    public var incrementHint: String
    public var primaryMuscles: [Muscle]
    public var secondaryMuscles: [Muscle]

    public init(
        id: String, name: String, isTimed: Bool = false, isPerSide: Bool = false, cue: String = "",
        steps: [String] = [], guideURL: String? = nil, incrementHint: String = "smallest weight increase",
        primaryMuscles: [Muscle] = [], secondaryMuscles: [Muscle] = []
    ) {
        self.id = id
        self.name = name
        self.isTimed = isTimed
        self.isPerSide = isPerSide
        self.cue = cue
        self.steps = steps
        self.guideURL = guideURL
        self.incrementHint = incrementHint
        self.primaryMuscles = primaryMuscles
        self.secondaryMuscles = secondaryMuscles
    }
}

/// How much of an exercise a block asks for.
public struct Prescription: Codable, Hashable, Identifiable {
    public var exerciseID: String
    public var sets: Int
    public var rampUpSets: Int
    public var finisherSets: Int
    public var repMin: Int
    public var repMax: Int
    public var restSeconds: Int
    public var isOptional: Bool

    public var id: String { exerciseID }

    public init(
        exerciseID: String, sets: Int, repMin: Int, repMax: Int, restSeconds: Int,
        rampUpSets: Int? = nil, finisherSets: Int? = nil, isOptional: Bool = false
    ) {
        self.exerciseID = exerciseID
        self.sets = max(1, sets)
        self.rampUpSets = max(1, rampUpSets ?? min(sets, 2))
        self.finisherSets = max(1, finisherSets ?? min(sets, 2))
        self.repMin = max(1, repMin)
        self.repMax = max(self.repMin, repMax)
        self.restSeconds = max(15, restSeconds)
        self.isOptional = isOptional
    }
}

public enum Program: String, Codable, CaseIterable, Identifiable {
    /// Workouts done at home with a few pieces of equipment. No ramp-up weeks and no weekly target.
    case upperBody, forearm, home, custom

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .upperBody: return "Upper body"
        case .forearm: return "Forearm"
        case .home: return "Home"
        case .custom: return "Custom"
        }
    }
}

public enum TrainingPhase: String, Codable, CaseIterable {
    case rampUp, standard, finisher

    public var title: String {
        switch self {
        case .rampUp: return "Ramp-up"
        case .standard: return "Standard"
        case .finisher: return "Short finisher"
        }
    }
}

public enum PhaseSetting: String, Codable, CaseIterable, Identifiable {
    case automatic, rampUp, standard, finisher

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .automatic: return "Automatic by training week"
        case .rampUp: return TrainingPhase.rampUp.title
        case .standard: return TrainingPhase.standard.title
        case .finisher: return TrainingPhase.finisher.title
        }
    }
}

/// A stackable group of exercises, such as "Upper A" or "Forearm B".
public struct WorkoutBlock: Codable, Hashable, Identifiable {
    public var id: String
    public var name: String
    public var shortName: String
    public var focus: String
    public var program: Program
    public var items: [Prescription]

    public init(
        id: String, name: String, shortName: String? = nil, focus: String = "",
        program: Program = .custom, items: [Prescription]
    ) {
        self.id = id
        self.name = name
        self.shortName = shortName ?? name
        self.focus = focus
        self.program = program
        self.items = items
    }
}

/// One block inside a saved workout. `items` is set only when the exercise list was customized.
public struct RoutineBlock: Codable, Hashable, Identifiable {
    public var blockID: String
    public var items: [Prescription]?

    public var id: String { blockID }

    public init(blockID: String, items: [Prescription]? = nil) {
        self.blockID = blockID
        self.items = items
    }
}

/// A saved workout: an ordered stack of blocks that can be repeated.
public struct Routine: Codable, Hashable, Identifiable {
    public var id: UUID
    public var name: String
    public var blocks: [RoutineBlock]

    public init(id: UUID = UUID(), name: String, blocks: [RoutineBlock]) {
        self.id = id
        self.name = name
        self.blocks = blocks
    }
}

// MARK: - The workout in progress

public struct SetEntry: Codable, Hashable, Identifiable {
    public var id: UUID
    public var weight: Double?
    public var reps: Int?
    public var rir: Double?
    public var isDone: Bool
    /// True once the user types a value; prefilled values alone are never logged.
    public var isEdited: Bool

    public init(
        id: UUID = UUID(), weight: Double? = nil, reps: Int? = nil, rir: Double? = nil,
        isDone: Bool = false, isEdited: Bool = false
    ) {
        self.id = id
        self.weight = weight
        self.reps = reps
        self.rir = rir
        self.isDone = isDone
        self.isEdited = isEdited
    }

    public var hasResult: Bool {
        isDone || (isEdited && (weight != nil || reps != nil || rir != nil))
    }
}

public struct SessionExercise: Codable, Hashable, Identifiable {
    public var id: UUID
    public var prescription: Prescription
    public var sets: [SetEntry]

    public var exerciseID: String { prescription.exerciseID }
    public var hasResult: Bool { sets.contains { $0.hasResult } }

    public init(id: UUID = UUID(), prescription: Prescription, sets: [SetEntry]) {
        self.id = id
        self.prescription = prescription
        self.sets = sets
    }
}

public struct SessionBlock: Codable, Hashable, Identifiable {
    public var id: UUID
    public var blockID: String
    public var name: String
    public var shortName: String
    public var program: Program
    public var phase: TrainingPhase
    public var exercises: [SessionExercise]

    public var hasResult: Bool { exercises.contains { $0.hasResult } }
    public var completedSets: Int { exercises.reduce(0) { $0 + $1.sets.filter(\.isDone).count } }
    public var totalSets: Int { exercises.reduce(0) { $0 + $1.sets.count } }

    public init(
        id: UUID = UUID(), blockID: String, name: String, shortName: String, program: Program,
        phase: TrainingPhase, exercises: [SessionExercise]
    ) {
        self.id = id
        self.blockID = blockID
        self.name = name
        self.shortName = shortName
        self.program = program
        self.phase = phase
        self.exercises = exercises
    }
}

public struct ActiveSession: Codable, Hashable, Identifiable {
    public var id: UUID
    public var routineID: UUID?
    public var customName: String?
    public var scheduledID: String?
    public var startedAt: Date
    public var day: Day
    public var notes: String
    public var unit: WeightUnit
    public var blocks: [SessionBlock]

    public var title: String {
        if let customName, !customName.isEmpty { return customName }
        if blocks.isEmpty { return "Empty workout" }
        return blocks.map(\.shortName).joined(separator: " + ")
    }

    public var hasResult: Bool { blocks.contains { $0.hasResult } }
    public var completedSets: Int { blocks.reduce(0) { $0 + $1.completedSets } }
    public var totalSets: Int { blocks.reduce(0) { $0 + $1.totalSets } }

    public init(
        id: UUID = UUID(), routineID: UUID? = nil, customName: String? = nil, scheduledID: String? = nil,
        startedAt: Date, day: Day, notes: String = "", unit: WeightUnit, blocks: [SessionBlock]
    ) {
        self.id = id
        self.routineID = routineID
        self.customName = customName
        self.scheduledID = scheduledID
        self.startedAt = startedAt
        self.day = day
        self.notes = notes
        self.unit = unit
        self.blocks = blocks
    }
}

// MARK: - Records

public struct LoggedSet: Codable, Hashable {
    public var weight: Double?
    public var reps: Int?
    public var rir: Double?
    public var isDone: Bool

    public init(weight: Double? = nil, reps: Int? = nil, rir: Double? = nil, isDone: Bool = true) {
        self.weight = weight
        self.reps = reps
        self.rir = rir
        self.isDone = isDone
    }
}

public struct LoggedExercise: Codable, Hashable, Identifiable {
    public var id: UUID
    public var exerciseID: String
    public var name: String
    public var isTimed: Bool
    public var blockID: String?
    public var sets: [LoggedSet]

    public init(
        id: UUID = UUID(), exerciseID: String, name: String, isTimed: Bool = false,
        blockID: String? = nil, sets: [LoggedSet]
    ) {
        self.id = id
        self.exerciseID = exerciseID
        self.name = name
        self.isTimed = isTimed
        self.blockID = blockID
        self.sets = sets
    }
}

public struct WorkoutLog: Codable, Hashable, Identifiable {
    public var id: UUID
    public var day: Day
    public var name: String
    /// Blocks that have at least one logged set.
    public var blockIDs: [String]
    public var routineID: UUID?
    public var scheduledID: String?
    public var unit: WeightUnit
    public var durationMinutes: Int?
    public var notes: String
    public var exercises: [LoggedExercise]
    public var createdAt: Date

    public var setCount: Int { exercises.reduce(0) { $0 + $1.sets.count } }

    public init(
        id: UUID = UUID(), day: Day, name: String, blockIDs: [String], routineID: UUID? = nil,
        scheduledID: String? = nil, unit: WeightUnit, durationMinutes: Int? = nil, notes: String = "",
        exercises: [LoggedExercise], createdAt: Date
    ) {
        self.id = id
        self.day = day
        self.name = name
        self.blockIDs = blockIDs
        self.routineID = routineID
        self.scheduledID = scheduledID
        self.unit = unit
        self.durationMinutes = durationMinutes
        self.notes = notes
        self.exercises = exercises
        self.createdAt = createdAt
    }
}

public struct BodyMeasurement: Codable, Hashable, Identifiable {
    public var id: UUID
    public var day: Day
    public var left: Double?
    public var right: Double?
    public var unit: LengthUnit
    public var bodyWeight: Double?
    public var proteinGrams: Int?
    public var notes: String
    public var createdAt: Date

    public init(
        id: UUID = UUID(), day: Day, left: Double?, right: Double?, unit: LengthUnit,
        bodyWeight: Double? = nil, proteinGrams: Int? = nil, notes: String = "", createdAt: Date
    ) {
        self.id = id
        self.day = day
        self.left = left
        self.right = right
        self.unit = unit
        self.bodyWeight = bodyWeight
        self.proteinGrams = proteinGrams
        self.notes = notes
        self.createdAt = createdAt
    }
}

public enum TodoCategory: String, Codable, CaseIterable, Identifiable {
    case productivity = "Productivity"
    case cleaning = "Cleaning"
    case workout = "Workout"
    case health = "Health"
    case errand = "Errand"
    case other = "Other"

    public var id: String { rawValue }
}

public enum TodoTier: String, Codable, CaseIterable, Identifiable {
    case floor, bonus

    public var id: String { rawValue }
    public var title: String { self == .floor ? "Daily floor (must-do)" : "Bonus (if energy)" }
}

public struct TodoItem: Codable, Hashable, Identifiable {
    public var id: UUID
    public var day: Day
    public var text: String
    public var category: TodoCategory
    public var tier: TodoTier
    public var estimatedMinutes: Int?
    public var isDone: Bool
    public var createdAt: Date

    public init(
        id: UUID = UUID(), day: Day, text: String, category: TodoCategory = .productivity,
        tier: TodoTier = .floor, estimatedMinutes: Int? = nil, isDone: Bool = false, createdAt: Date
    ) {
        self.id = id
        self.day = day
        self.text = text
        self.category = category
        self.tier = tier
        self.estimatedMinutes = estimatedMinutes
        self.isDone = isDone
        self.createdAt = createdAt
    }
}

// MARK: - Scheduling

/// A saved workout placed on one specific date.
public struct PlannedWorkout: Codable, Hashable, Identifiable {
    public var id: UUID
    public var day: Day
    public var title: String
    public var routineID: UUID?
    public var notes: String

    public init(id: UUID = UUID(), day: Day, title: String, routineID: UUID?, notes: String = "") {
        self.id = id
        self.day = day
        self.title = title
        self.routineID = routineID
        self.notes = notes
    }
}

/// An open-ended rotation of saved workouts on chosen weekdays.
public struct TrainingSchedule: Codable, Hashable {
    /// Nil turns the rotation off.
    public var startDay: Day?
    /// `Calendar` weekday numbers; 2, 4 and 6 are Monday, Wednesday and Friday.
    public var weekdays: [Int]
    public var rotation: [UUID]

    public init(startDay: Day? = nil, weekdays: [Int] = [2, 4, 6], rotation: [UUID] = []) {
        self.startDay = startDay
        self.weekdays = weekdays
        self.rotation = rotation
    }
}
