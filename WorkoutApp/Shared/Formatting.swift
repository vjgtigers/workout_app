import SwiftUI
import WorkoutCore

extension Day {
    /// "Mon, Dec 7"
    var shortText: String {
        date().formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    /// "Today", "Tomorrow", "Yesterday" or the short date.
    func relativeText(to today: Day) -> String {
        switch today.days(until: self) {
        case 0: return "Today"
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
        default: return shortText
        }
    }
}

extension Binding where Value == Day {
    var asDate: Binding<Date> {
        Binding<Date>(get: { wrappedValue.date() }, set: { wrappedValue = Day($0) })
    }
}

extension Double {
    var trimmedText: String {
        formatted(.number.precision(.fractionLength(0...2)).grouping(.never))
    }
}

func minutesText(_ minutes: Int) -> String {
    if minutes < 60 { return "\(minutes) min" }
    let remainder = minutes % 60
    return remainder == 0 ? "\(minutes / 60)h" : "\(minutes / 60)h \(remainder)m"
}

func setSummary(_ sets: [LoggedSet], unit: WeightUnit, isTimed: Bool) -> String {
    sets.map { set in
        let reps = set.reps.map(String.init) ?? "–"
        if isTimed { return "\(reps) sec" }
        guard let weight = set.weight else { return "\(reps) reps" }
        return "\(weight.trimmedText) \(unit.rawValue) × \(reps)"
    }
    .joined(separator: ", ")
}
