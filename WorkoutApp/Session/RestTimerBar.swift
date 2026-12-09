import SwiftUI
import WorkoutCore

struct RestTimerBar: View {
    @Environment(WorkoutStore.self) private var store

    var body: some View {
        if store.restTimer.isActive {
            TimelineView(.periodic(from: .now, by: 0.5)) { context in
                bar(remaining: store.restTimer.remainingSeconds(now: context.date))
            }
        }
    }

    private func bar(remaining: Int) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading) {
                Text(String(format: "%d:%02d", remaining / 60, remaining % 60))
                    .font(.title.monospacedDigit().bold())
                    .foregroundStyle(remaining == 0 ? Color.green : Color.primary)
                Text(remaining == 0 ? "Rest complete" : store.restTimer.label)
                    .font(.caption)
                    .lineLimit(1)
            }
            Spacer()
            if remaining > 0 {
                Button(store.restTimer.isPaused ? "Resume" : "Pause",
                       systemImage: store.restTimer.isPaused ? "play.fill" : "pause.fill") {
                    store.toggleRestPause()
                }
                .labelStyle(.iconOnly)
            }
            Button("+15s") { store.extendRest() }
            Button("Close", systemImage: "xmark") { store.stopRest() }
                .labelStyle(.iconOnly)
        }
        .buttonStyle(.bordered)
        .padding()
        .background(.regularMaterial)
    }
}
