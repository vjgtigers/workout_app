import SwiftUI
import WorkoutCore

struct MoreView: View {
    var body: some View {
        NavigationStack {
            List {
                NavigationLink {
                    ProgressChartsView()
                } label: {
                    Label("Exercise progress", systemImage: "chart.line.uptrend.xyaxis")
                }
                NavigationLink {
                    MeasurementsView()
                } label: {
                    Label("Measurements", systemImage: "ruler")
                }
                NavigationLink {
                    ScheduleView()
                } label: {
                    Label("Schedule", systemImage: "calendar")
                }
                NavigationLink {
                    TodoView()
                } label: {
                    Label("Daily to-do", systemImage: "checklist")
                }
                NavigationLink {
                    SettingsView()
                } label: {
                    Label("Settings and backup", systemImage: "gearshape")
                }
            }
            .navigationTitle("More")
            .activeWorkoutBar()
        }
    }
}
