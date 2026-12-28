import Foundation

/// Something from the person's day that Apple Health knows, with a question to write about. An entry
/// keeps its words and nothing else.
public struct DayFact: Codable, Equatable, Sendable, Identifiable {
    public enum Kind: String, Codable, CaseIterable, Sendable, Identifiable {
        case movement, daylight, sleep, mood, mindful
        public var id: Self { self }
    }

    public let kind: Kind
    /// "38 minute walk"
    public let title: String
    /// "Today, 5:10 PM"
    public let detail: String
    public let question: String

    public var id: String { "\(kind.rawValue).\(title).\(detail)" }

    /// - Parameter name: what it was, such as "walk".
    public static func movement(_ name: String, minutes: Int, at time: String) -> DayFact? {
        guard minutes >= 5 else { return nil }
        let question = switch name {
        case "walk", "hike": "You went for a \(name) today. What did you notice on the way?"
        case "run", "ride", "swim": "You went for a \(name) today. What went through your mind?"
        default: "You moved for \(minutes) minutes today. How does your body feel now?"
        }
        return DayFact(kind: .movement, title: "\(minutes) minute \(name)", detail: "Today, \(time)", question: question)
    }

    public static func daylight(minutes: Int) -> DayFact? {
        guard minutes >= 10 else { return nil }
        return DayFact(
            kind: .daylight, title: "\(length(minutes)) outside", detail: "In daylight today",
            question: "You were outside today. What was the light like?")
    }

    public static func sleep(minutes: Int) -> DayFact? {
        guard minutes >= 60 else { return nil }
        return DayFact(
            kind: .sleep, title: length(minutes), detail: "Asleep last night",
            question: "You slept for about \(hours(minutes)). How did you wake up?")
    }

    public static func mood(_ mood: Mood, at time: String) -> DayFact {
        let question = switch mood.pleasantness {
        case ..<0: "Something was heavy at \(time). Would you like to put it into words?"
        case 0: "You stopped at \(time) to see how you were. What was on your mind?"
        default: "You felt good at \(time). What was behind it?"
        }
        return DayFact(kind: .mood, title: Mood.name(mood.pleasantness), detail: "Mood at \(time)", question: question)
    }

    public static func mindful(minutes: Int) -> DayFact? {
        guard minutes >= 1 else { return nil }
        return DayFact(
            kind: .mindful, title: "\(minutes) quiet min", detail: "In another app",
            question: "You found some quiet elsewhere today. What stayed with you?")
    }

    /// "52 min", "2 h" or "7 h 10 min"
    static func length(_ minutes: Int) -> String {
        guard minutes >= 60 else { return "\(minutes) min" }
        return "\(minutes / 60) h" + (minutes % 60 == 0 ? "" : " \(minutes % 60) min")
    }

    private static func hours(_ minutes: Int) -> String {
        let hours = Int((Double(minutes) / 60).rounded())
        return hours == 1 ? "an hour" : "\(hours) hours"
    }

    /// How many minutes the stretches cover together. A watch and a phone often record the same ones.
    public static func minutes(of stretches: [DateInterval]) -> Int {
        var total: TimeInterval = 0, end = Date.distantPast
        for stretch in stretches.sorted(by: { $0.start < $1.start }) where stretch.end > end {
            total += stretch.end.timeIntervalSince(max(stretch.start, end))
            end = stretch.end
        }
        return Int((total / 60).rounded())
    }
}
