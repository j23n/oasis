import Foundation

/// When someone was in a practice, for Apple Health's mindful minutes. It counts only the time that
/// was really spent there: not a pause, and not an app that was put away.
public struct QuietTime: Equatable, Sendable {
    /// The longest stretch that counts without a sign of life, such as the next step.
    static let longest: TimeInterval = 30 * 60
    static let shortest: TimeInterval = 30

    private var stretches: [DateInterval] = []
    private var since: Date?

    public init() {}

    public var isCounting: Bool { since != nil }

    public mutating func start(at now: Date) {
        if since == nil { since = now }
    }

    public mutating func stop(at now: Date) {
        guard let start = since else { return }
        since = nil
        let end = min(max(now, start), start.addingTimeInterval(Self.longest))
        if let last = stretches.last, start.timeIntervalSince(last.end) < 2 {
            stretches[stretches.count - 1] = DateInterval(start: last.start, end: max(last.end, end))
        } else if end > start {
            stretches.append(DateInterval(start: start, end: end))
        }
    }

    /// What to save: one entry for the whole session, or nothing when it was only a glance. It starts
    /// with the session and is as long as the time that counts, so a break shortens it.
    public var toSave: DateInterval? {
        let time = stretches.reduce(0) { $0 + $1.duration }
        guard let first = stretches.first, time >= Self.shortest else { return nil }
        return DateInterval(start: first.start, duration: time)
    }
}
