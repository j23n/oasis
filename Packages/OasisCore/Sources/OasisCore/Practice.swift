import Foundation

/// What a step of a check-in can be. The raw values are stored, so they never change.
public enum Practice: String, Codable, CodingKeyRepresentable, CaseIterable, Sendable, Identifiable {
    case breathe, scripture, silence, gratitude, journaling, prayer, learn, guided

    public var id: Self { self }

    public var title: String {
        switch self {
        case .breathe: "Breathwork"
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

    /// Shows a clock, and waits for Start.
    public var hasClock: Bool { self == .silence || self == .guided }
    /// Finishes a last step when its timer ends.
    public var finishesAutomatically: Bool { hasClock || self == .breathe }
    /// Shows time left in the step and its progress.
    public var showsTimeLeft: Bool { finishesAutomatically }
    /// Keeps the screen on while the clock runs.
    public var keepsAwake: Bool { finishesAutomatically || self == .prayer }
    /// Needs no long text, so the watch has it too.
    public var isOnWatch: Bool { self != .scripture && self != .learn }
    /// Done with closed eyes, on a dark screen.
    public var isCalm: Bool { hasClock || self == .breathe }
}

/// The four pauses of a day. The raw values are stored, so they never change. Each has its own tree and its own color.
public enum TimeOfDay: String, Codable, CodingKeyRepresentable, CaseIterable, Sendable, Identifiable {
    case morning, midday, evening, night

    public var id: Self { self }
    public var index: Int { Self.allCases.firstIndex(of: self) ?? 0 }

    public var title: String {
        switch self {
        case .morning: "First Light"
        case .midday: "Midday Pause"
        case .evening: "Examen"
        case .night: "Entrust"
        }
    }

    /// For narrow places.
    public var shortTitle: String { self == .midday ? "Midday" : title }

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
