import Foundation

/// What the app says: the passages with their questions, the journal's prompts and the guided
/// meditations. The passages are references only, so their words always come from the Bible text.
public enum Content {
    public struct Reading: Hashable, Sendable {
        public let passage: Passage
        public let question: String

        init(_ passage: Passage, _ question: String) {
            self.passage = passage
            self.question = question
        }
    }

    public struct Guide: Hashable, Sendable {
        public let title: String
        public let lines: [String]

        /// The line to say when this much of the time has gone by.
        public func line(at progress: Double) -> Int {
            min(lines.count - 1, max(0, Int(progress * Double(lines.count))))
        }
    }

    public static func reading(for time: TimeOfDay, on day: Day, in calendar: Calendar) -> Reading {
        pick(readings[time] ?? [], day, calendar) ?? Reading(Passage("PSA", 23, 1), "What do you have enough of today?")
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

    private static func pick<T>(_ list: [T], _ day: Day, _ calendar: Calendar) -> T? {
        guard !list.isEmpty else { return nil }
        return list[((day.number(in: calendar) % list.count) + list.count) % list.count]
    }

    static let readings: [TimeOfDay: [Reading]] = [
        .morning: [
            Reading(Passage("PSA", 118, 24), "What would you like to be glad about today?"),
            Reading(Passage("LAM", 3, 22, through: 23), "What feels new this morning, even if it is small?"),
            Reading(Passage("PSA", 5, 3), "What would you like to say first today?"),
            Reading(Passage("ISA", 43, 19), "Where might something new be starting?"),
            Reading(Passage("PSA", 143, 8), "Which way are you going today, and with whom?"),
            Reading(Passage("MAT", 5, 14, through: 16), "Who could use a little light from you today?"),
            Reading(Passage("PSA", 90, 14), "What would make today feel full enough?"),
            Reading(Passage("ISA", 40, 31), "What do you need strength for today?"),
            Reading(Passage("PSA", 19, 1), "What is the sky like this morning?"),
            Reading(Passage("ROM", 15, 13), "What are you hoping for?"),
        ],
        .midday: [
            Reading(Passage("PSA", 23, 2), "Read it slowly, twice. Which word would you like to keep for this afternoon?"),
            Reading(Passage("PHP", 4, 6, through: 7), "What could you put down for the next hour?"),
            Reading(Passage("MRK", 6, 31), "What would a little rest look like today?"),
            Reading(Passage("PSA", 46, 10), "What happens when you stop for a moment?"),
            Reading(Passage("PHP", 4, 8), "What have you seen today that was good?"),
            Reading(Passage("JHN", 15, 5), "What keeps you connected when the day gets busy?"),
            Reading(Passage("MAT", 11, 28, through: 30), "What are you carrying that you could share?"),
            Reading(Passage("ECC", 3, 11), "What was beautiful in its time today?"),
            Reading(Passage("PSA", 121, 1, through: 2), "Where do you look when you need help?"),
            Reading(Passage("GAL", 5, 22, through: 23), "Which of these would help you most this afternoon?"),
        ],
        .evening: [
            Reading(Passage("PSA", 23, 3), "What restored you a little today?"),
            Reading(Passage("COL", 3, 12, through: 14), "Who was kind to you today?"),
            Reading(Passage("1TH", 5, 16, through: 18), "What can you give thanks for as the day ends?"),
            Reading(Passage("RUT", 1, 16), "Who has stayed with you?"),
            Reading(Passage("1JN", 4, 7), "Where did you see love today?"),
            Reading(Passage("ROM", 12, 12), "What are you being patient about?"),
            Reading(Passage("PSA", 133, 1), "Who would you like at your table this week?"),
            Reading(Passage("MIC", 6, 8), "What did walking humbly look like today?"),
            Reading(Passage("LUK", 24, 29), "Who would you like to keep company with this evening?"),
            Reading(Passage("PSA", 103, 1, through: 2), "What would you not like to forget about today?"),
        ],
        .night: [
            Reading(Passage("PSA", 4, 8), "What can wait until tomorrow?"),
            Reading(Passage("PSA", 63, 6, through: 7), "What are you glad to remember tonight?"),
            Reading(Passage("JHN", 14, 27), "Where do you feel peace right now?"),
            Reading(Passage("PSA", 139, 11, through: 12), "What does the dark sound like tonight?"),
            Reading(Passage("ZEP", 3, 17), "What would it be like to be sung over?"),
            Reading(Passage("PSA", 121, 3, through: 4), "Who is keeping watch, so that you can sleep?"),
            Reading(Passage("MAT", 6, 34), "What can you leave for tomorrow?"),
            Reading(Passage("PSA", 23, 6), "Where did goodness follow you today?"),
            Reading(Passage("PRO", 3, 24), "What would help you sleep well?"),
            Reading(Passage("PSA", 62, 5, through: 6), "What are you resting on?"),
        ],
    ]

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
