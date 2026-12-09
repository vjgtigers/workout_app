/// When to ask for an App Store rating: right after finishing a workout, once there are a few in
/// History, and at most once per app version. iOS adds its own limit (a few times a year) and may
/// not show the prompt at all, so asking is only a request.
public enum ReviewRules {
    /// Workouts in History (imported ones included) before the first request.
    public static let workoutsBeforeAsking = 3

    public static func shouldAsk(workoutsLogged: Int, lastAskedVersion: String?, currentVersion: String) -> Bool {
        workoutsLogged >= workoutsBeforeAsking && lastAskedVersion != currentVersion
    }
}
