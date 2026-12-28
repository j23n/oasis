import Foundation

/// A countdown that keeps its time while the app is in the background, because it holds dates and
/// not ticks.
public struct StepClock: Equatable, Sendable {
    public let length: TimeInterval
    private var spent: TimeInterval = 0
    private var since: Date?

    public init(minutes: Int) { length = TimeInterval(minutes * 60) }

    public var isRunning: Bool { since != nil }

    public mutating func start(at now: Date) {
        if since == nil { since = now }
    }

    public mutating func pause(at now: Date) {
        spent = elapsed(at: now)
        since = nil
    }

    public func elapsed(at now: Date) -> TimeInterval {
        spent + (since.map { max(0, now.timeIntervalSince($0)) } ?? 0)
    }

    public func left(at now: Date) -> TimeInterval { max(0, length - elapsed(at: now)) }
    public func isOver(at now: Date) -> Bool { left(at: now) <= 0 }

    /// How much has gone by, from 0 to 1.
    public func progress(at now: Date) -> Double {
        length > 0 ? min(1, elapsed(at: now) / length) : 1
    }

    /// When a running clock gets to the end.
    public func end(at now: Date) -> Date? { isRunning ? now.addingTimeInterval(left(at: now)) : nil }

    /// "2:57"
    public func label(at now: Date) -> String {
        let seconds = Int(left(at: now).rounded(.up))
        return "\(seconds / 60):" + (seconds % 60 < 10 ? "0" : "") + "\(seconds % 60)"
    }

    /// "2 min", then "No rush".
    public func gentleLabel(at now: Date) -> String {
        let left = left(at: now)
        return left > 0 ? "\(Int((left / 60).rounded(.up))) min" : "No rush"
    }
}

/// Four seconds in, six seconds out.
public struct Breath: Equatable, Sendable {
    public static let inhale: TimeInterval = 4
    public static let exhale: TimeInterval = 6

    public let isIn: Bool
    /// How full the lungs are, from 0 to 1, eased at both ends.
    public let fullness: Double

    public init(at elapsed: TimeInterval) {
        let time = max(0, elapsed).truncatingRemainder(dividingBy: Self.inhale + Self.exhale)
        isIn = time < Self.inhale
        let part = isIn ? time / Self.inhale : 1 - (time - Self.inhale) / Self.exhale
        fullness = (1 - cos(part * .pi)) / 2
    }
}

/// A check-in, or one practice on its own, while someone does it.
public struct Session: Equatable, Sendable {
    /// None for a practice on its own, which grows nothing.
    public let time: TimeOfDay?
    public let steps: [Practice]
    public private(set) var lengths: [Int]
    public private(set) var index = 0
    public var clock: StepClock

    public init(checkIn: CheckIn, now: Date) {
        self.init(time: checkIn.time, steps: checkIn.steps, lengths: checkIn.steps.map(checkIn.length), now: now)
    }

    public init(practice: Practice, minutes: Int? = nil, now: Date) {
        self.init(time: nil, steps: [practice], lengths: [minutes ?? practice.defaultMinutes], now: now)
    }

    private init(time: TimeOfDay?, steps: [Practice], lengths: [Int], now: Date) {
        self.time = time
        self.steps = steps
        self.lengths = lengths
        clock = StepClock(minutes: lengths[0])
        if !steps[0].hasClock { clock.start(at: now) }
    }

    public var step: Practice { steps[index] }
    public var minutes: Int { lengths[index] }
    public var isLast: Bool { index == steps.count - 1 }

    /// Changes how long a step with a clock takes, before it starts.
    public func canChange(longer: Bool, at now: Date) -> Bool { next(longer: longer, at: now) != nil }

    public mutating func change(longer: Bool, at now: Date) {
        guard let length = next(longer: longer, at: now) else { return }
        lengths[index] = length
        clock = StepClock(minutes: length)
    }

    private func next(longer: Bool, at now: Date) -> Int? {
        guard step.hasClock, !clock.isRunning, clock.elapsed(at: now) == 0 else { return nil }
        return CheckIn.length(after: minutes, longer: longer)
    }

    /// The time of a step that moves on by itself is over.
    public func isReadyToMoveOn(at now: Date) -> Bool { step.movesOn && clock.isRunning && clock.isOver(at: now) }

    /// Goes to the next step. When the last one flowed into it, a step with a clock starts as well, so
    /// that nobody has to open their eyes.
    public mutating func advance(at now: Date, flowing: Bool = false) {
        guard !isLast else { return }
        index += 1
        clock = StepClock(minutes: lengths[index])
        if flowing || !step.hasClock { clock.start(at: now) }
    }
}
