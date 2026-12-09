import Foundation

/// A calendar date with no time or time zone, written as "YYYY-MM-DD".
public struct Day: Hashable, Comparable, Codable, CustomStringConvertible {
    /// Days since 1970-01-01.
    private let ordinal: Int

    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    private init(ordinal: Int) {
        self.ordinal = ordinal
    }

    public init?(year: Int, month: Int, day: Int) {
        let requested = DateComponents(year: year, month: month, day: day)
        guard let date = Day.utc.date(from: requested) else { return nil }
        let resolved = Day.utc.dateComponents([.year, .month, .day], from: date)
        guard resolved.year == year, resolved.month == month, resolved.day == day else { return nil }
        ordinal = Int((date.timeIntervalSince1970 / 86_400).rounded(.down))
    }

    public init?(_ text: String) {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2])
        else { return nil }
        self.init(year: year, month: month, day: day)
    }

    /// The date a wall calendar shows at `date` in the given time zone.
    public init(_ date: Date, timeZone: TimeZone = .current) {
        var calendar = Day.utc
        calendar.timeZone = timeZone
        let local = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: local.year!, month: local.month!, day: local.day!)!
    }

    public var description: String {
        let parts = Day.utc.dateComponents([.year, .month, .day], from: noonUTC)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    /// 1 is Sunday through 7 for Saturday, matching `Calendar`.
    public var weekday: Int {
        Day.utc.component(.weekday, from: noonUTC)
    }

    /// The Monday on or before this day.
    public var startOfWeek: Day {
        adding(days: -((weekday + 5) % 7))
    }

    private var noonUTC: Date {
        Date(timeIntervalSince1970: Double(ordinal) * 86_400 + 43_200)
    }

    /// Noon on this day in the given time zone, for date pickers and formatting.
    public func date(in timeZone: TimeZone = .current) -> Date {
        var calendar = Day.utc
        let parts = calendar.dateComponents([.year, .month, .day], from: noonUTC)
        calendar.timeZone = timeZone
        return calendar.date(from: DateComponents(year: parts.year, month: parts.month, day: parts.day, hour: 12))!
    }

    public func adding(days: Int) -> Day {
        Day(ordinal: ordinal + days)
    }

    public func days(until other: Day) -> Int {
        other.ordinal - ordinal
    }

    public static func < (lhs: Day, rhs: Day) -> Bool {
        lhs.ordinal < rhs.ordinal
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let day = Day(text) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date: \(text)")
        }
        self = day
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }
}
