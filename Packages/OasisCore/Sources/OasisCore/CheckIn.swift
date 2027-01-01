import Foundation

/// One of the day's four check-ins: when it is, what is in it, and how long each step takes.
public struct CheckIn: Codable, Equatable, Sendable, Identifiable {
    public static let lengths = [1, 2, 3, 4, 5, 7, 10, 15, 20, 25, 30]
    static let lastMinute = 24 * 60 - 1

    public let time: TimeOfDay
    /// Minutes after midnight.
    public private(set) var minute: Int
    /// Never empty.
    public private(set) var steps: [Practice]
    private var minutes: [Practice: Int]
    public var reminds: Bool
    public var speaks: Bool
    /// Scripture reads the plan, and not the verse for the day.
    public var followsPlan: Bool

    public var id: TimeOfDay { time }

    public init(
        time: TimeOfDay, minute: Int, steps: [Practice], minutes: [Practice: Int] = [:],
        reminds: Bool = true, speaks: Bool = false, followsPlan: Bool = false
    ) {
        self.time = time
        self.minute = min(max(minute, 0), Self.lastMinute)
        self.steps = steps.isEmpty ? [.breathe] : steps
        self.minutes = minutes
        self.reminds = reminds
        self.speaks = speaks
        self.followsPlan = followsPlan
    }

    public static func starting(_ time: TimeOfDay) -> CheckIn {
        switch time {
        case .morning: CheckIn(time: time, minute: 6 * 60 + 45, steps: [.breathe, .scripture, .prayer])
        case .midday: CheckIn(time: time, minute: 12 * 60 + 30, steps: [.breathe, .scripture, .silence, .gratitude])
        case .evening: CheckIn(time: time, minute: 18 * 60, steps: [.breathe, .scripture, .journaling])
        case .night: CheckIn(time: time, minute: 21 * 60 + 30, steps: [.breathe, .gratitude, .silence])
        }
    }

    public var total: Int { steps.reduce(0) { $0 + length(of: $1) } }
    public var addable: [Practice] { Practice.allCases.filter { !steps.contains($0) } }
    public var canRemove: Bool { steps.count > 1 }

    public func length(of step: Practice) -> Int { minutes[step] ?? step.defaultMinutes }

    public func canChange(_ step: Practice, longer: Bool) -> Bool { next(step, longer: longer) != nil }

    public mutating func change(_ step: Practice, longer: Bool) {
        if let length = next(step, longer: longer) { minutes[step] = length }
    }

    private func next(_ step: Practice, longer: Bool) -> Int? {
        Self.length(after: length(of: step), longer: longer)
    }

    static func length(after now: Int, longer: Bool) -> Int? {
        longer ? lengths.first { $0 > now } : lengths.last { $0 < now }
    }

    public mutating func add(_ step: Practice) {
        if !steps.contains(step) { steps.append(step) }
    }

    public mutating func remove(_ step: Practice) {
        if canRemove { steps.removeAll { $0 == step } }
    }

    public mutating func moveUp(_ step: Practice) {
        guard let index = steps.firstIndex(of: step), index > 0 else { return }
        steps.swapAt(index, index - 1)
    }

    /// What the watch does of it. Reading and learning by heart stay on the iPhone. When nothing is left,
    /// it is a pause to breathe.
    public var onWatch: CheckIn {
        var short = self
        short.steps = steps.filter(\.isOnWatch)
        if short.steps.isEmpty { short.steps = [.breathe] }
        return short
    }

    /// Moves the check-in by a number of minutes, and stops at the ends of the day.
    public mutating func shift(by minutes: Int) {
        minute = min(max(minute + minutes, 0), Self.lastMinute)
    }

    // A step that a newer version of the app added is left out, not an error.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let names = try values.decode([String].self, forKey: .steps)
        let lengths = try values.decodeIfPresent([String: Int].self, forKey: .minutes) ?? [:]
        self.init(
            time: try values.decode(TimeOfDay.self, forKey: .time),
            minute: try values.decode(Int.self, forKey: .minute),
            steps: names.compactMap(Practice.init),
            minutes: Dictionary(uniqueKeysWithValues: lengths.compactMap { name, length in
                Practice(rawValue: name).map { ($0, min(max(length, 1), 30)) }
            }),
            reminds: try values.decodeIfPresent(Bool.self, forKey: .reminds) ?? true,
            speaks: try values.decodeIfPresent(Bool.self, forKey: .speaks) ?? false,
            followsPlan: try values.decodeIfPresent(Bool.self, forKey: .followsPlan) ?? false)
    }
}
