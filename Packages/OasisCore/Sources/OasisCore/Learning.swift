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

/// A verse with some of its words hidden, in four levels.
public struct HiddenWords: Equatable, Sendable {
    public enum Level: Int, CaseIterable, Sendable, Identifiable {
        case read, hints, almost, recall
        public var id: Self { self }

        public var title: String {
            switch self {
            case .read: "Read"
            case .hints: "Hints"
            case .almost: "Almost"
            case .recall: "Recall"
            }
        }

        public var next: Level? { Level(rawValue: rawValue + 1) }
    }

    public let words: [String]
    /// Another level hides the words again that were shown.
    public var level: Level { didSet { shown = [] } }
    private var shown: Set<Int> = []

    public init(_ text: String, level: Level = .read) {
        words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        self.level = level
    }

    public func hides(_ index: Int) -> Bool {
        guard !shown.contains(index) else { return false }
        return switch level {
        case .read: false
        case .hints: index % 4 == 3 || (words.count < 4 && index == words.count - 1)
        case .almost: index % 2 == 1
        case .recall: true
        }
    }

    public mutating func show(_ index: Int) { shown.insert(index) }
}
