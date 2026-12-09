import SwiftUI
import WorkoutCore

@main
struct WorkoutTrackerApp: App {
    @State private var store = WorkoutStore(
        file: DataFile(url: URL.applicationSupportDirectory.appending(path: "workout-data.json"))
    )
    @State private var router = AppRouter()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(router)
        }
    }
}
