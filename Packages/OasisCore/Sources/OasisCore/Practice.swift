import Foundation

/// What a step of a check-in can be. The raw values are stored, so they never change.
public enum Practice: String, Codable, CodingKeyRepresentable, CaseIterable, Sendable, Identifiable {
    case breathe, scripture, silence, gratitude, journaling, prayer, learn, guided

    public var id: Self { self }

    public var title: String {
        switch self {
        case .breathe: "Breathe"
        case .scripture: "Scripture"
        case .silence: "Silence"
        case .gratitude: "Gratitude"
        case .journaling: "Journaling"
        case .prayer: "Prayer"
        case .learn: "Learn by heart"
        case .guided: "Guided meditation"
        }
    }

    public var defaultMinutes: Int {
        switch self {
        case .breathe, .gratitude, .learn: 1
        case .scripture, .prayer: 2
        case .silence, .journaling: 3
        case .guided: 5
        }
    }

    /// Shows a clock and waits for Start. The others start by themselves and never cut anyone off.
    public var hasClock: Bool { self == .silence || self == .guided }
}

/// The four check-ins of a day. Each has its own tree and its own color.
public enum TimeOfDay: String, Codable, CodingKeyRepresentable, CaseIterable, Sendable, Identifiable {
    case morning, midday, evening, night

    public var id: Self { self }
    public var index: Int { Self.allCases.firstIndex(of: self) ?? 0 }

    public var title: String {
        switch self {
        case .morning: "Morning"
        case .midday: "Midday"
        case .evening: "Evening"
        case .night: "Night"
        }
    }

    public var tree: Tree {
        switch self {
        case .morning: .almond
        case .midday: .palm
        case .evening: .pomegranate
        case .night: .cedar
        }
    }
}

public enum Tree: String, CaseIterable, Sendable {
    case almond, palm, pomegranate, cedar

    public var name: String {
        switch self {
        case .almond: "almond tree"
        case .palm: "palm"
        case .pomegranate: "pomegranate"
        case .cedar: "cedar"
        }
    }
}
