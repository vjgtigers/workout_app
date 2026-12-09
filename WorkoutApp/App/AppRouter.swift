import Observation
import SwiftUI
import WorkoutCore

enum AppTab: Hashable {
    case today, workouts, body, history, more
}

struct StartRequest: Identifiable {
    let id = UUID()
    var blocks: [RoutineBlock]
    var routineID: UUID?
    var scheduledID: String?
    var name: String?

    init(blocks: [RoutineBlock], routineID: UUID? = nil, scheduledID: String? = nil, name: String? = nil) {
        self.blocks = blocks
        self.routineID = routineID
        self.scheduledID = scheduledID
        self.name = name
    }

    init(routine: Routine, scheduledID: String? = nil) {
        self.init(blocks: routine.blocks, routineID: routine.id, scheduledID: scheduledID, name: routine.name)
    }
}

/// Which tab is showing and whether the workout screen is open.
@Observable
final class AppRouter {
    var tab: AppTab = .today
    var isShowingSession = false
    /// Set when starting would discard a workout that has results, so the user can choose.
    var pendingStart: StartRequest?
    /// Workouts finished since the app started, counted when Done closes the recap. The rating prompt watches it.
    var finishedWorkouts = 0

    func start(_ request: StartRequest, in store: WorkoutStore) {
        let started = store.startSession(
            blocks: request.blocks, routineID: request.routineID,
            scheduledID: request.scheduledID, name: request.name
        )
        if started {
            isShowingSession = true
        } else {
            pendingStart = request
        }
    }

    func addToWorkout(_ blocks: [RoutineBlock], in store: WorkoutStore) {
        store.addBlocks(blocks)
        isShowingSession = true
    }
}
