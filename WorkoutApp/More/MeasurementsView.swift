import Charts
import SwiftUI
import WorkoutCore

struct MeasurementsView: View {
    @Environment(WorkoutStore.self) private var store
    @State private var isAdding = false
    @State private var pendingDelete: BodyMeasurement?

    var body: some View {
        List {
            Section {
                Text("Cold, unflexed forearm circumference, 1–2 inches below the elbow crease, every four weeks.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if !store.data.measurements.isEmpty {
                Section("Forearm trend") { chart }
            }
            Section("Entries") {
                if store.data.measurements.isEmpty {
                    Text("No measurements recorded yet.").foregroundStyle(.secondary)
                }
                ForEach(store.data.measurements) { entry in
                    VStack(alignment: .leading) {
                        Text("\(entry.day.shortText): L \(entry.left?.trimmedText ?? "–") · R \(entry.right?.trimmedText ?? "–") \(entry.unit.rawValue)")
                        let extras = details(entry)
                        if !extras.isEmpty {
                            Text(extras).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions {
                        Button("Delete", role: .destructive) { pendingDelete = entry }
                    }
                }
            }
        }
        .navigationTitle("Measurements")
        .toolbar {
            Button("Add", systemImage: "plus") { isAdding = true }
        }
        .sheet(isPresented: $isAdding) {
            MeasurementForm()
                .environment(store)
        }
        .confirmationDialog(
            "Delete this measurement?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible, presenting: pendingDelete
        ) { entry in
            Button("Delete", role: .destructive) { store.deleteMeasurement(entry.id) }
        }
    }

    private var chart: some View {
        let unit = store.data.settings.lengthUnit
        let entries = Array(store.data.measurements.reversed())
        func converted(_ value: Double, from source: LengthUnit) -> Double {
            guard source != unit else { return value }
            return source == .inches ? value * 2.54 : value / 2.54
        }
        return Chart {
            ForEach(entries) { entry in
                if let left = entry.left {
                    LineMark(x: .value("Date", entry.day.date()), y: .value(unit.rawValue, converted(left, from: entry.unit)),
                             series: .value("Arm", "Left"))
                        .foregroundStyle(by: .value("Arm", "Left"))
                }
                if let right = entry.right {
                    LineMark(x: .value("Date", entry.day.date()), y: .value(unit.rawValue, converted(right, from: entry.unit)),
                             series: .value("Arm", "Right"))
                        .foregroundStyle(by: .value("Arm", "Right"))
                }
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .frame(height: 220)
    }

    private func details(_ entry: BodyMeasurement) -> String {
        var parts: [String] = []
        if let weight = entry.bodyWeight { parts.append("Body weight \(weight.trimmedText)") }
        if let protein = entry.proteinGrams { parts.append("\(protein) g protein") }
        if !entry.notes.isEmpty { parts.append(entry.notes) }
        return parts.joined(separator: " · ")
    }
}

private struct MeasurementForm: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var day: Day?
    @State private var left: Double?
    @State private var right: Double?
    @State private var bodyWeight: Double?
    @State private var protein: Double?
    @State private var notes = ""

    var body: some View {
        NavigationStack {
            Form {
                DatePicker(
                    "Date",
                    selection: Binding(get: { (day ?? store.today).date() }, set: { day = Day($0) }),
                    displayedComponents: .date
                )
                Section("Circumference (\(store.data.settings.lengthUnit.rawValue))") {
                    LabeledContent("Left") { NumberField(placeholder: "–", value: left) { left = $0 } }
                    LabeledContent("Right") { NumberField(placeholder: "–", value: right) { right = $0 } }
                }
                Section("Optional") {
                    LabeledContent("Body weight (\(store.data.settings.weightUnit.rawValue))") {
                        NumberField(placeholder: "–", value: bodyWeight) { bodyWeight = $0 }
                    }
                    LabeledContent("Protein (g/day)") {
                        NumberField(placeholder: "–", value: protein, allowsDecimal: false) { protein = $0 }
                    }
                    TextField("Notes", text: $notes)
                }
            }
            .navigationTitle("New measurement")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(left == nil && right == nil)
                }
            }
            .keyboardDoneBar()
        }
        .storeErrorAlert()
    }

    private func save() {
        let entry = BodyMeasurement(
            day: day ?? store.today, left: left, right: right, unit: store.data.settings.lengthUnit,
            bodyWeight: bodyWeight, proteinGrams: protein.map { Int($0) }, notes: notes,
            createdAt: store.currentDate
        )
        do {
            try store.addMeasurement(entry)
            dismiss()
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }
}
