import SwiftUI
import WorkoutCore

/// The ad shown once each time the app starts (not when it comes back from the background), and
/// only when `AdRules` allows it: after the first weeks of training and never mid-workout.
/// It is a placeholder: there is no ad network yet, so it shows its own text and sends nothing anywhere.
enum LaunchAd {
    /// The on/off switch, kept on this phone only, not in the workout data or backups.
    static let settingKey = "showsLaunchAd"
    static let isOnByDefault = true
}

/// Puts the ad over the whole app when it starts, if the switch is on and the rules allow it.
private struct LaunchAdPresenter: ViewModifier {
    @Environment(WorkoutStore.self) private var store
    @AppStorage(LaunchAd.settingKey) private var isEnabled = LaunchAd.isOnByDefault
    @State private var hasChecked = false
    @State private var isShowing = false

    func body(content: Content) -> some View {
        content
            .overlay {
                if isShowing {
                    LaunchAdView { withAnimation(.easeOut(duration: 0.2)) { isShowing = false } }
                        .transition(.opacity)
                }
            }
            .onAppear {
                // Only the first appearance in this launch can show it.
                guard !hasChecked else { return }
                hasChecked = true
                isShowing = isEnabled && AdRules.allowsLaunchAd(data: store.data, today: store.today)
            }
    }
}

private struct LaunchAdView: View {
    let close: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 16) {
                HStack {
                    Text("Ad")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.secondary.opacity(0.2), in: Capsule())
                    Spacer()
                    Button(action: close) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityLabel("Close ad")
                }
                Image(systemName: "megaphone.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                Text("Your ad here")
                    .font(.title2.weight(.bold))
                Text("This space is for an ad. It is a placeholder until a real one is added.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Button("Continue to app", action: close)
                    .buttonStyle(.borderedProminent)
            }
            .padding(24)
            .frame(maxWidth: 340)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20))
            .shadow(radius: 20)
            .padding(24)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
    }
}

extension View {
    func launchAd() -> some View {
        modifier(LaunchAdPresenter())
    }
}
