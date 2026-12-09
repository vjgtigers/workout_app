import Foundation

/// Built-in and user-created exercises and blocks, looked up by id.
public struct Library {
    public let exercises: [Exercise]
    public let blocks: [WorkoutBlock]
    private let exercisesByID: [String: Exercise]
    private let blocksByID: [String: WorkoutBlock]

    public init(data: AppData) {
        exercises = Catalog.exercises + data.customExercises
        blocks = Catalog.blocks + data.customBlocks
        exercisesByID = Dictionary(exercises.map { ($0.id, $0) }, uniquingKeysWith: { _, custom in custom })
        blocksByID = Dictionary(blocks.map { ($0.id, $0) }, uniquingKeysWith: { _, custom in custom })
    }

    public func exercise(_ id: String) -> Exercise? { exercisesByID[id] }
    public func block(_ id: String) -> WorkoutBlock? { blocksByID[id] }

    /// A placeholder keeps a deleted custom exercise readable instead of crashing.
    public func exerciseOrPlaceholder(_ id: String) -> Exercise {
        exercisesByID[id] ?? Exercise(id: id, name: "Removed exercise")
    }

    public func blocks(in program: Program) -> [WorkoutBlock] {
        blocks.filter { $0.program == program }
    }

    /// The exercises a saved workout will actually run, in order.
    public func exercises(in routine: Routine) -> [Exercise] {
        routine.blocks.flatMap { entry in
            (entry.items ?? block(entry.blockID)?.items ?? []).compactMap { exercise($0.exerciseID) }
        }
    }

    public func exercises(in block: WorkoutBlock) -> [Exercise] {
        block.items.compactMap { exercise($0.exerciseID) }
    }
}
