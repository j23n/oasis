import Foundation

/// What the app says: the daily verse, the journal's prompts and the guided meditations. The verse is a
/// reference only, so its words always come from the Bible text.
public enum Content {
    public struct Guide: Hashable, Sendable {
        public let title: String
        public let lines: [String]

        /// The line to say when this much of the time has gone by.
        public func line(at progress: Double) -> Int {
            min(lines.count - 1, max(0, Int(progress * Double(lines.count))))
        }
    }

    /// The daily verse, from Daily Light: the morning's until the afternoon, then the evening's.
    public static func reading(for time: TimeOfDay, on day: Day, in calendar: Calendar) -> Passage {
        guard let entry = DailyLight.entry(on: day, in: calendar) else { return Passage("PSA", 23, 1) }
        return switch time {
        case .morning, .midday: entry.morning
        case .evening, .night: entry.evening
        }
    }

    public static func guide(for time: TimeOfDay) -> Guide {
        switch time {
        case .morning: morningGuide
        case .midday, .evening: quietWaters
        case .night: lookingBack
        }
    }

    public static func prompt(_ number: Int) -> String {
        prompts[((number % prompts.count) + prompts.count) % prompts.count]
    }

    static let prompts = [
        "Where did you notice grace today?", "What are you carrying that you could set down?",
        "What made you glad today?", "What do you want to carry into tomorrow?", "Who are you thankful for, and why?",
        "Where did you feel most at home today?", "What are you learning slowly?", "What did you notice outside?",
        "What would you like to say to God today?", "What are you hoping for?", "When did you laugh?",
        "What was harder than it looked?", "What would you like to let go of?", "Which words have stayed with you?",
        "Who could use a kind word from you?", "What does rest look like for you this week?", "What surprised you?",
        "What did you make, mend or finish?", "What would you do with a free afternoon?", "What are you waiting for?",
        "What felt like a gift?", "Where would you like more courage?", "What do you love about where you live?",
        "What did someone teach you?", "What would you like to ask?", "What was the best thing you ate or drank?",
        "What is going well that nobody has noticed?", "What did you forgive, or would you like to?",
        "What does a good day look like for you?", "Which song fits today?", "What would you tell yourself a year ago?",
        "What is one small thing you can do tomorrow?",
    ]

    static let quietWaters = Guide(title: "Quiet waters", lines: [
        "Sit however is comfortable. There is nothing to get right.",
        "Let your shoulders drop. Let your hands be still.",
        "Notice your breath, without changing it.",
        "Picture water in the shade. It is clear, and it is hardly moving.",
        "He leads me beside quiet waters.",
        "You did not have to find the way here. You were led.",
        "If a thought comes by, let it float past. The water stays.",
        "What would you like to set down on the bank?",
        "Set it down. It can wait for you there.",
        "He leads me beside quiet waters.",
        "Take one deeper breath.",
        "When you are ready, look up. The quiet comes with you.",
    ])

    static let morningGuide = Guide(title: "A new day", lines: [
        "Sit where you can feel the light, or imagine it.",
        "Breathe in, and notice that you are awake.",
        "This is the day that the LORD has made.",
        "Nobody has used this day before you.",
        "Think of one person you will meet today.",
        "Wish them something good.",
        "Think of one thing you will do today.",
        "You do not have to do it alone.",
        "This is the day that the LORD has made.",
        "Take one deeper breath, and begin.",
    ])

    static let lookingBack = Guide(title: "Looking back", lines: [
        "The day is done. You can put it down.",
        "Let your body be heavy.",
        "Go back to this morning. What was the light like?",
        "Walk through the day slowly, as if you were showing it to a friend.",
        "Stop at one good moment. Stay there for a while.",
        "Say thank you for it, in your own words.",
        "Is there a moment you would like to do again? Hand it over. It is late.",
        "Think of someone who was part of today. Wish them a good night.",
        "In peace I will lie down and sleep.",
        "Rest well.",
    ])
}
