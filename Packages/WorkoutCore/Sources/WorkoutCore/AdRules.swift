/// When the ad shown at app start is allowed.
public enum AdRules {
    /// Weeks with no ad at all, counted from the day of the first logged workout.
    public static let adFreeWeeks = 4

    /// True once `adFreeWeeks` have passed since the first logged workout, and only when no
    /// workout is in progress, so reopening the app mid-workout never shows an ad.
    /// Someone who has not logged a workout yet never sees one.
    public static func allowsLaunchAd(data: AppData, today: Day) -> Bool {
        guard data.activeSession == nil, let firstWorkout = data.logs.map(\.day).min() else { return false }
        return firstWorkout.days(until: today) >= adFreeWeeks * 7
    }
}
