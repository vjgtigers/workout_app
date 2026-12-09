import Foundation

public struct Settings: Codable, Hashable {
    public var weightUnit: WeightUnit
    public var lengthUnit: LengthUnit
    public var upperBodyPhase: PhaseSetting
    public var forearmPhase: PhaseSetting

    public init(
        weightUnit: WeightUnit = .lb, lengthUnit: LengthUnit = .inches,
        upperBodyPhase: PhaseSetting = .automatic, forearmPhase: PhaseSetting = .automatic
    ) {
        self.weightUnit = weightUnit
        self.lengthUnit = lengthUnit
        self.upperBodyPhase = upperBodyPhase
        self.forearmPhase = forearmPhase
    }
}

/// Everything the app stores, saved as one JSON document.
public struct AppData: Codable, Hashable {
    public static let formatIdentifier = "workout-app"

    public var format: String
    public var version: Int
    public var settings: Settings
    public var customExercises: [Exercise]
    public var customBlocks: [WorkoutBlock]
    public var routines: [Routine]
    public var schedule: TrainingSchedule
    public var plannedWorkouts: [PlannedWorkout]
    public var activeSession: ActiveSession?
    /// Newest first.
    public var logs: [WorkoutLog]
    /// Newest first.
    public var measurements: [BodyMeasurement]
    /// The daily to-do list was removed from the app. The stored items are kept, unread, so saved
    /// data and backups from before the removal are not lost on the next save.
    public var todos: [TodoItem]

    public init() {
        format = AppData.formatIdentifier
        version = 1
        settings = Settings()
        customExercises = []
        customBlocks = []
        routines = Catalog.defaultRoutines
        schedule = TrainingSchedule(rotation: Catalog.defaultRoutines.map(\.id))
        plannedWorkouts = []
        activeSession = nil
        logs = []
        measurements = []
        todos = []
    }

    /// Missing keys fall back to defaults so files written by older builds keep loading.
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppData()
        format = try values.decode(String.self, forKey: .format)
        version = try values.decodeIfPresent(Int.self, forKey: .version) ?? defaults.version
        settings = try values.decodeIfPresent(Settings.self, forKey: .settings) ?? defaults.settings
        customExercises = try values.decodeIfPresent([Exercise].self, forKey: .customExercises) ?? []
        customBlocks = try values.decodeIfPresent([WorkoutBlock].self, forKey: .customBlocks) ?? []
        routines = try values.decodeIfPresent([Routine].self, forKey: .routines) ?? defaults.routines
        schedule = try values.decodeIfPresent(TrainingSchedule.self, forKey: .schedule) ?? defaults.schedule
        plannedWorkouts = try values.decodeIfPresent([PlannedWorkout].self, forKey: .plannedWorkouts) ?? []
        activeSession = try values.decodeIfPresent(ActiveSession.self, forKey: .activeSession)
        logs = try values.decodeIfPresent([WorkoutLog].self, forKey: .logs) ?? []
        measurements = try values.decodeIfPresent([BodyMeasurement].self, forKey: .measurements) ?? []
        todos = try values.decodeIfPresent([TodoItem].self, forKey: .todos) ?? []
    }

    mutating func sortRecords() {
        logs.sort { ($0.day, $0.createdAt) > ($1.day, $1.createdAt) }
        measurements.sort { ($0.day, $0.createdAt) > ($1.day, $1.createdAt) }
    }
}
