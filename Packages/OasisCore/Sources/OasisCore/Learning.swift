import Foundation

/// A verse someone is learning by heart. It comes back after a longer and longer time.
public struct LearningVerse: Codable, Equatable, Sendable, Identifiable {
    static let gaps = [1, 3, 7, 14, 30, 60]

    public let ref: VerseRef
    /// How many times in a row it was remembered.
    public private(set) var level: Int
    public private(set) var due: Day

    public var id: VerseRef { ref }

    public init(ref: VerseRef, today: Day) {
        self.ref = ref
        level = 0
        due = today
    }

    public mutating func practiced(remembered: Bool, on day: Day, in calendar: Calendar) {
        level = remembered ? level + 1 : 0
        due = day.adding(Self.gaps[min(max(level - 1, 0), Self.gaps.count - 1)], in: calendar)
    }
}

/// A verse with some of its words hidden: a few at first, then every other one, then all.
public struct HiddenWords: Equatable, Sendable {
    public static let all = 3

    public let words: [String]
    public private(set) var level = 1
    private var shown: Set<Int> = []

    public init(_ text: String) { words = text.split(separator: " ").map(String.init) }

    public func hides(_ index: Int) -> Bool {
        guard !shown.contains(index) else { return false }
        return switch level {
        case 0: false
        case 1: index % 4 == 2
        case 2: index % 4 == 2 || index % 2 == 0
        default: true
        }
    }

    public var canHideMore: Bool { level < Self.all }

    public mutating func hideMore() {
        level = min(level + 1, Self.all)
        shown = []
    }

    public mutating func showAll() {
        level = 0
        shown = []
    }

    public mutating func show(_ index: Int) { shown.insert(index) }
}
