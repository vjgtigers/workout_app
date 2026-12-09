import Foundation

/// A workout placed on a date, either from the rotation or planned by hand.
public struct ScheduledEntry: Identifiable, Hashable {
    public let id: String
    public let day: Day
    public let title: String
    public let routineID: UUID?
    public let notes: String
    /// Set for hand-planned entries, which can be removed.
    public let plannedID: UUID?
}

public struct Recovery: Hashable {
    public let program: Program
    public let lastDay: Day
    public let readyAt: Date
}

public struct Suggestion: Hashable {
    public let blocks: [RoutineBlock]
    public let routineID: UUID?
    public let scheduledID: String?
    public let title: String
    public let reason: String
    public let recoveries: [Recovery]
}

public enum Planning {
    public static let recoveryInterval: TimeInterval = 48 * 60 * 60
    private static let weeklyForearmSessions = 2

    // MARK: - Schedule

    public static func rotationEntries(
        _ schedule: TrainingSchedule, routines: [Routine], from day: Day, count: Int
    ) -> [ScheduledEntry] {
        let weekdays = Set(schedule.weekdays.filter { (1...7).contains($0) })
        let rotation = schedule.rotation.compactMap { id in routines.first { $0.id == id } }
        guard let start = schedule.startDay, !weekdays.isEmpty, !rotation.isEmpty, count > 0 else { return [] }

        let first = max(start, day)
        let fullWeeks = start.days(until: first) / 7
        var sessionNumber = fullWeeks * weekdays.count
        var current = start.adding(days: fullWeeks * 7)
        var entries: [ScheduledEntry] = []

        while entries.count < count {
            if weekdays.contains(current.weekday) {
                let routine = rotation[sessionNumber % rotation.count]
                sessionNumber += 1
                if current >= first {
                    entries.append(ScheduledEntry(
                        id: "rotation-\(current)", day: current, title: routine.name,
                        routineID: routine.id, notes: "", plannedID: nil
                    ))
                }
            }
            current = current.adding(days: 1)
        }
        return entries
    }

    /// Upcoming entries from `day` on, oldest first, including ones already logged.
    public static func upcoming(data: AppData, from day: Day, count: Int = 9) -> [ScheduledEntry] {
        let planned = data.plannedWorkouts
            .filter { $0.day >= day }
            .map { workout in
                ScheduledEntry(
                    id: "planned-\(workout.id.uuidString)", day: workout.day, title: workout.title,
                    routineID: workout.routineID, notes: workout.notes, plannedID: workout.id
                )
            }
        let rotation = rotationEntries(data.schedule, routines: data.routines, from: day, count: count)
        return (planned + rotation).sorted { ($0.day, $0.plannedID == nil ? 1 : 0) < ($1.day, $1.plannedID == nil ? 1 : 0) }
    }

    public static func isCompleted(_ entry: ScheduledEntry, logs: [WorkoutLog]) -> Bool {
        logs.contains { $0.scheduledID == entry.id }
    }

    // MARK: - Recovery

    public static func recovery(
        for program: Program, data: AppData, library: Library, now: Date, timeZone: TimeZone
    ) -> Recovery? {
        guard let latest = data.logs.first(where: { Training.includes($0, program: program, library: library) })
        else { return nil }
        // A workout logged after the fact has no real clock time, so assume noon.
        let savedSameDay = Day(latest.createdAt, timeZone: timeZone) == latest.day
        let finished = savedSameDay ? latest.createdAt : latest.day.date(in: timeZone)
        let readyAt = finished.addingTimeInterval(recoveryInterval)
        guard now < readyAt else { return nil }
        return Recovery(program: program, lastDay: latest.day, readyAt: readyAt)
    }

    // MARK: - Suggestion

    /// The block after the one most recently logged in a program's rotation.
    public static func nextBlock(in program: Program, data: AppData, library: Library) -> WorkoutBlock? {
        let blocks = library.blocks(in: program)
        guard !blocks.isEmpty else { return nil }
        for log in data.logs {
            if let last = log.blockIDs.last(where: { id in blocks.contains { $0.id == id } }),
               let index = blocks.firstIndex(where: { $0.id == last }) {
                return blocks[(index + 1) % blocks.count]
            }
        }
        return blocks[0]
    }

    public static func suggestion(data: AppData, library: Library, now: Date, timeZone: TimeZone) -> Suggestion {
        let today = Day(now, timeZone: timeZone)
        let recoveries = [Program.upperBody, .forearm].compactMap {
            recovery(for: $0, data: data, library: library, now: now, timeZone: timeZone)
        }

        let scheduled = upcoming(data: data, from: today, count: 1).first { entry in
            entry.day == today && !isCompleted(entry, logs: data.logs)
        }
        if let scheduled, let routine = data.routines.first(where: { $0.id == scheduled.routineID }) {
            return Suggestion(
                blocks: routine.blocks, routineID: routine.id, scheduledID: scheduled.id,
                title: scheduled.title, reason: "On your schedule for today", recoveries: recoveries
            )
        }

        var blocks: [WorkoutBlock] = []
        if let upper = nextBlock(in: .upperBody, data: data, library: library) {
            blocks.append(upper)
        }
        // Forearm work goes at the end of upper-body days, up to twice a week once tendons have recovered.
        let isUpperDay = blocks.first.map { $0.id != "legs-shoulders" } ?? true
        let weekStart = today.startOfWeek
        let forearmSessions = data.logs.filter {
            $0.day >= weekStart && Training.includes($0, program: .forearm, library: library)
        }.count
        let forearmRecovered = !recoveries.contains { $0.program == .forearm }
        if isUpperDay, forearmRecovered, forearmSessions < weeklyForearmSessions,
           let forearm = nextBlock(in: .forearm, data: data, library: library) {
            blocks.append(forearm)
        }

        let trainedToday = data.logs.contains { $0.day == today }
        return Suggestion(
            blocks: blocks.map { RoutineBlock(blockID: $0.id) }, routineID: nil, scheduledID: nil,
            title: blocks.map(\.shortName).joined(separator: " + "),
            reason: trainedToday ? "Already trained today, this is next in line" : "Next in your rotation",
            recoveries: recoveries
        )
    }
}
