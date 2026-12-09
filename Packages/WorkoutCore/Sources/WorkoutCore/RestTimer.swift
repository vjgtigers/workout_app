import Foundation

/// A countdown defined by its end time, so it stays correct while the app is in the background.
public struct RestTimer: Equatable {
    public private(set) var label = ""
    public private(set) var duration: TimeInterval = 0
    /// Set while counting down.
    public private(set) var endDate: Date?
    private var pausedRemaining: TimeInterval?

    public init() {}

    public var isActive: Bool { endDate != nil || pausedRemaining != nil }
    public var isPaused: Bool { pausedRemaining != nil }

    public mutating func start(seconds: Int, label: String, now: Date) {
        self.label = label
        duration = TimeInterval(seconds)
        endDate = now.addingTimeInterval(duration)
        pausedRemaining = nil
    }

    public func remainingSeconds(now: Date) -> Int {
        let remaining = pausedRemaining ?? endDate.map { $0.timeIntervalSince(now) } ?? 0
        return max(0, Int(remaining.rounded(.up)))
    }

    public mutating func pause(now: Date) {
        guard let endDate, endDate > now else { return }
        pausedRemaining = endDate.timeIntervalSince(now)
        self.endDate = nil
    }

    public mutating func resume(now: Date) {
        guard let pausedRemaining else { return }
        endDate = now.addingTimeInterval(pausedRemaining)
        self.pausedRemaining = nil
    }

    /// Adds time, restarting from zero if the countdown already finished.
    public mutating func extend(seconds: Int, now: Date) {
        guard isActive else { return }
        let extra = TimeInterval(seconds)
        if let pausedRemaining {
            self.pausedRemaining = pausedRemaining + extra
        } else if let endDate {
            self.endDate = max(endDate, now).addingTimeInterval(extra)
        }
        duration += extra
    }

    public mutating func stop() {
        endDate = nil
        pausedRemaining = nil
    }
}
