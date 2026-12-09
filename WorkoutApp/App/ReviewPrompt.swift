import StoreKit
import SwiftUI
import WorkoutCore

/// Asks for an App Store rating a moment after Done closes a workout's recap, when `ReviewRules` allows it.
private struct ReviewPrompter: ViewModifier {
    @Environment(WorkoutStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.requestReview) private var requestReview
    /// The app version last asked about, kept on this phone only.
    @AppStorage("lastReviewPromptVersion") private var lastAskedVersion = ""

    func body(content: Content) -> some View {
        content.task(id: router.finishedWorkouts) {
            guard router.finishedWorkouts > 0 else { return }
            // Let the workout screen and its recap close first, so the request does not appear over them.
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, !router.isShowingSession else { return }
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
            guard ReviewRules.shouldAsk(
                workoutsLogged: store.data.logs.count,
                lastAskedVersion: lastAskedVersion.isEmpty ? nil : lastAskedVersion,
                currentVersion: version
            ) else { return }
            lastAskedVersion = version
            requestReview()
        }
    }
}

extension View {
    func reviewPrompt() -> some View {
        modifier(ReviewPrompter())
    }
}
