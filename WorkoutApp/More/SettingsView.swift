import SwiftUI
import UniformTypeIdentifiers
import WorkoutCore

struct SettingsView: View {
    @Environment(WorkoutStore.self) private var store

    @State private var isImporting = false
    @State private var backupToRestore: Data?
    @State private var exportURL: URL?
    @State private var statusMessage: String?
    #if DEBUG
    @AppStorage(LaunchAd.settingKey) private var showsLaunchAd = LaunchAd.isOnByDefault
    #endif

    var body: some View {
        Form {
            units
            phases
            backup
            #if DEBUG
            developer
            #endif
            Section("Credits") {
                Text("3D anatomy: BodyParts3D, © The Database Center for Life Science (2008 Life Science Integrated Database Center), licensed under CC Attribution-Share Alike 2.1 Japan. The meshes were simplified, grouped and slightly edited for this app.")
                    .font(.footnote)
                Link("License", destination: URL(string: "https://creativecommons.org/licenses/by-sa/2.1/jp/deed.en")!)
            }
        }
        .navigationTitle("Settings")
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
            read(result)
        }
        .confirmationDialog(
            "Replace everything with this backup?",
            isPresented: Binding(get: { backupToRestore != nil }, set: { if !$0 { backupToRestore = nil } }),
            titleVisibility: .visible, presenting: backupToRestore
        ) { bytes in
            Button("Replace my data", role: .destructive) { runImport(bytes) }
        } message: { _ in
            Text("Your current workouts and measurements will be overwritten.")
        }
    }

    private var units: some View {
        Section("Units") {
            Picker("Weight", selection: Binding(
                get: { store.data.settings.weightUnit }, set: { store.setWeightUnit($0) }
            )) {
                ForEach(WeightUnit.allCases) { Text($0.rawValue).tag($0) }
            }
            Picker("Measurements", selection: Binding(
                get: { store.data.settings.lengthUnit }, set: { store.setLengthUnit($0) }
            )) {
                ForEach(LengthUnit.allCases) { Text($0.rawValue).tag($0) }
            }
        }
    }

    private var phases: some View {
        Section("Training phase") {
            Picker("Upper body", selection: Binding(
                get: { store.data.settings.upperBodyPhase },
                set: { store.setPhase($0, for: .upperBody) }
            )) {
                ForEach(PhaseSetting.allCases.filter { $0 != .finisher }) { Text($0.title).tag($0) }
            }
            Picker("Forearm", selection: Binding(
                get: { store.data.settings.forearmPhase },
                set: { store.setPhase($0, for: .forearm) }
            )) {
                ForEach(PhaseSetting.allCases) { Text($0.title).tag($0) }
            }
        }
    }

    private var backup: some View {
        Section {
            Button("Import Iron Log or backup file", systemImage: "square.and.arrow.down") {
                isImporting = true
            }
            Button("Prepare a backup", systemImage: "externaldrive") { prepareBackup() }
            if let exportURL {
                ShareLink("Share \(exportURL.lastPathComponent)", item: exportURL)
            }
            if let statusMessage {
                Text(statusMessage).font(.footnote)
            }
        } header: {
            Text("Import and backup")
        } footer: {
            Text("In Iron Log, use Export JSON, then send that file to this phone. Importing it adds your history without removing anything here.")
        }
    }

    #if DEBUG
    /// Switches for development. Debug builds only, so they never reach a release build.
    private var developer: some View {
        Section {
            Toggle("Show ad when the app opens", isOn: $showsLaunchAd)
        } header: {
            Text("Developer")
        } footer: {
            Text("Even when on, the ad only shows once \(AdRules.adFreeWeeks) weeks have passed since the first logged workout, and never while a workout is in progress. Takes effect the next time the app starts. This section only appears in debug builds.")
        }
    }
    #endif

    private func read(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let isScoped = url.startAccessingSecurityScopedResource()
            defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
            let bytes = try Data(contentsOf: url)
            if WorkoutStore.isBackup(bytes) {
                backupToRestore = bytes
            } else {
                runImport(bytes)
            }
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }

    private func runImport(_ bytes: Data) {
        do {
            statusMessage = try store.importData(bytes)
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }

    private func prepareBackup() {
        do {
            let url = URL.temporaryDirectory.appending(path: "workout-app-backup-\(store.today).json")
            try store.exportData().write(to: url, options: .atomic)
            exportURL = url
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }
}
