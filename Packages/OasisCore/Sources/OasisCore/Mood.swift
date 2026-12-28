import Foundation

/// How someone feels, in the three questions that Apple Health asks as well: how pleasant it is, which
/// words fit, and what is behind it.
public struct Mood: Codable, Equatable, Sendable {
    public static let range = -3...3

    /// From -3, very unpleasant, to 3, very pleasant.
    public let pleasantness: Int
    public let words: [Feeling]
    public let causes: [Cause]

    public init(_ pleasantness: Int, words: [Feeling] = [], causes: [Cause] = []) {
        self.pleasantness = min(max(pleasantness, Self.range.lowerBound), Self.range.upperBound)
        self.words = words
        self.causes = causes
    }

    /// Apple Health's number, from -1 to 1.
    public var valence: Double { Double(pleasantness) / 3 }

    public init(valence: Double) { self.init(Int((min(max(valence, -1), 1) * 3).rounded())) }

    /// The first word that was chosen, or else how pleasant it is.
    public var title: String { words.first?.title ?? Self.name(pleasantness) }

    public static func name(_ pleasantness: Int) -> String {
        switch pleasantness {
        case ...(-3): "Very unpleasant"
        case -2: "Unpleasant"
        case -1: "Slightly unpleasant"
        case 0: "Neutral"
        case 1: "Slightly pleasant"
        case 2: "Pleasant"
        default: "Very pleasant"
        }
    }

    private enum CodingKeys: String, CodingKey { case pleasantness, words, causes }

    // A word that a newer version of the app added is left out, not an error.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            try values.decode(Int.self, forKey: .pleasantness),
            words: (try values.decodeIfPresent([String].self, forKey: .words) ?? []).compactMap(Feeling.init),
            causes: (try values.decodeIfPresent([String].self, forKey: .causes) ?? []).compactMap(Cause.init))
    }
}

/// Words that Apple Health knows too. The raw values are stored, so they never change.
public enum Feeling: String, Codable, CaseIterable, Sendable, Identifiable {
    case grateful, peaceful, hopeful, joyful, calm, content, relieved, proud, happy, brave
    case indifferent, drained
    case sad, anxious, overwhelmed, lonely, angry, worried, discouraged, stressed

    public var id: Self { self }
    public var title: String { rawValue.capitalized }

    /// The words to choose from.
    public static func fitting(_ pleasantness: Int) -> [Feeling] {
        switch pleasantness {
        case ..<0: [.sad, .anxious, .overwhelmed, .lonely, .drained, .angry, .worried, .discouraged, .stressed]
        case 0: [.calm, .content, .peaceful, .indifferent, .drained, .hopeful]
        default: [.grateful, .peaceful, .hopeful, .joyful, .calm, .content, .relieved, .proud, .happy, .brave]
        }
    }
}

public enum Cause: String, Codable, CaseIterable, Sendable, Identifiable {
    case spirituality, family, friends, partner, work, health, selfCare, community, tasks, weather, money, currentEvents

    public var id: Self { self }

    public var title: String {
        switch self {
        case .selfCare: "Self-care"
        case .currentEvents: "Current events"
        default: rawValue.capitalized
        }
    }
}
