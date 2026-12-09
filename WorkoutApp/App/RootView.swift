import SwiftUI
import UIKit
import WorkoutCore

struct RootView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(AppRouter.self) private var router

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.tab) {
            TodayView()
                .tabItem { Label("Today", systemImage: "figure.strengthtraining.traditional") }
                .tag(AppTab.today)
            LibraryView()
                .tabItem { Label("Workouts", systemImage: "square.stack.3d.up") }
                .tag(AppTab.workouts)
            BodyTabView()
                .tabItem { Label("Body", systemImage: "figure.arms.open") }
                .tag(AppTab.body)
            HistoryView()
                .tabItem { Label("History", systemImage: "clock.arrow.circlepath") }
                .tag(AppTab.history)
            MoreView()
                .tabItem { Label("More", systemImage: "ellipsis.circle") }
                .tag(AppTab.more)
        }
        .launchAd()
        .reviewPrompt()
        .fullScreenCover(isPresented: $router.isShowingSession) {
            SessionView()
                .environment(store)
                .environment(router)
        }
        .modifier(PendingStartDialog())
        .storeErrorAlert()
        .onChange(of: store.restTimer.endDate) { _, endDate in
            RestNotifications.update(endDate: endDate, label: store.restTimer.label)
        }
        .task(id: store.restTimer.endDate) {
            await buzzWhenRestEnds(store.restTimer.endDate)
        }
    }

    private func buzzWhenRestEnds(_ endDate: Date?) async {
        guard let endDate, endDate > Date() else { return }
        try? await Task.sleep(for: .seconds(endDate.timeIntervalSinceNow))
        guard !Task.isCancelled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

/// Asks what to do when a new workout is started while another has results.
private struct PendingStartDialog: ViewModifier {
    @Environment(WorkoutStore.self) private var store
    @Environment(AppRouter.self) private var router

    func body(content: Content) -> some View {
        let isPresented = Binding(
            get: { router.pendingStart != nil },
            set: { if !$0 { router.pendingStart = nil } }
        )
        content.confirmationDialog(
            "A workout is already in progress", isPresented: isPresented,
            titleVisibility: .visible, presenting: router.pendingStart
        ) { request in
            Button("Add these blocks to it") {
                router.addToWorkout(request.blocks, in: store)
            }
            Button("Discard it and start new", role: .destructive) {
                store.discardSession()
                router.start(request, in: store)
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("\(store.session?.title ?? "It") has sets you have not saved.")
        }
    }
}

private struct StoreErrorAlert: ViewModifier {
    @Environment(WorkoutStore.self) private var store

    func body(content: Content) -> some View {
        let isPresented = Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )
        content.alert("Something went wrong", isPresented: isPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(store.errorMessage ?? "")
        }
    }
}

/// The strip above the tab bar that reopens the workout in progress.
private struct ActiveWorkoutBar: ViewModifier {
    @Environment(WorkoutStore.self) private var store
    @Environment(AppRouter.self) private var router

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom) {
            if let session = store.session {
                Button {
                    router.isShowingSession = true
                } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(session.title).font(.headline).lineLimit(1)
                            Text("\(session.completedSets) of \(session.totalSets) sets done")
                                .font(.caption)
                        }
                        Spacer()
                        Label("Resume", systemImage: "chevron.up")
                            .font(.subheadline.weight(.semibold))
                    }
                    .padding()
                    .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 14))
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
                    .padding(.horizontal)
                    .padding(.bottom, 4)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

extension View {
    func activeWorkoutBar() -> some View {
        modifier(ActiveWorkoutBar())
    }

    func storeErrorAlert() -> some View {
        modifier(StoreErrorAlert())
    }
}
