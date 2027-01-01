import Foundation

/// The color of a bookmark, which the verse also has on its page.
public enum BookmarkColor: String, Codable, CaseIterable, Sendable, Identifiable {
    case joy, peace, growth, love
    public var id: Self { self }
    public var title: String { rawValue.capitalized }
}

/// What someone said, as a sound file in `RecordingFolder`.
public struct Recording: Codable, Equatable, Sendable {
    public let file: String
    public let seconds: Int
    /// The words are in the entry's text. They are added once, so that they stay away when someone deletes them.
    public var isWrittenOut: Bool

    public init(file: String, seconds: Int, isWrittenOut: Bool = false) {
        self.file = file
        self.seconds = seconds
        self.isWrittenOut = isWrittenOut
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            file: try values.decode(String.self, forKey: .file),
            seconds: try values.decode(Int.self, forKey: .seconds),
            isWrittenOut: try values.decodeIfPresent(Bool.self, forKey: .isWrittenOut) ?? false)
    }

    /// "1:05"
    public var length: String { "\(seconds / 60):" + (seconds % 60 < 10 ? "0" : "") + "\(seconds % 60)" }
}

public struct Entry: Codable, Equatable, Sendable, Identifiable {
    /// The raw values are stored, so they never change.
    public enum Kind: String, Codable, Sendable { case journal, gratitude }

    /// The title of what Gratitude keeps.
    public static let thanks = "Thankful for"

    public let id: UUID
    public var kind: Kind
    public var title: String
    public var text: String
    public let date: Date
    public var recording: Recording?
    public var verse: VerseRef?
    public var mood: Mood?
    /// What it is about, from Apple Health.
    public var fact: DayFact?

    public init(
        id: UUID = UUID(), kind: Kind = .journal, title: String, text: String, date: Date, recording: Recording? = nil,
        verse: VerseRef? = nil, mood: Mood? = nil, fact: DayFact? = nil
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.text = text
        self.date = date
        self.recording = recording
        self.verse = verse
        self.mood = mood
        self.fact = fact
    }

    /// Earlier versions knew gratitude only by its title.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let title = try values.decode(String.self, forKey: .title)
        let kind = try values.decodeIfPresent(String.self, forKey: .kind)
        self.init(
            id: try values.decode(UUID.self, forKey: .id),
            kind: kind.map { Kind(rawValue: $0) ?? .journal } ?? (title == Self.thanks ? .gratitude : .journal),
            title: title,
            text: try values.decode(String.self, forKey: .text),
            date: try values.decode(Date.self, forKey: .date),
            recording: try values.decodeIfPresent(Recording.self, forKey: .recording),
            verse: try values.decodeIfPresent(VerseRef.self, forKey: .verse),
            mood: try values.decodeIfPresent(Mood.self, forKey: .mood),
            fact: try values.decodeIfPresent(DayFact.self, forKey: .fact))
    }

    /// A mood or a recording is worth keeping without words.
    public var isBlank: Bool { mood == nil && recording == nil && text.allSatisfy(\.isWhitespace) }

    /// Adds what was said in a recording after the text, if this entry still has it and misses the words.
    public mutating func writeOut(_ words: String, of recording: Recording) {
        guard self.recording?.file == recording.file, self.recording?.isWrittenOut == false else { return }
        self.recording?.isWrittenOut = true
        let words = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty else { return }
        let before = text.trimmingCharacters(in: .whitespacesAndNewlines)
        text = before.isEmpty ? words : before + "\n\n" + words
    }

    /// The title, or the start of the text when it has none.
    public var name: String {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard title.isEmpty else { return title }
        let words = text.split(whereSeparator: \.isWhitespace)
        return words.isEmpty ? "New entry" : words.prefix(6).joined(separator: " ") + (words.count > 6 ? "…" : "")
    }
}

/// A finished pause.
public struct Visit: Codable, Hashable, Sendable {
    public let day: Day
    public let time: TimeOfDay

    public init(day: Day, time: TimeOfDay) {
        self.day = day
        self.time = time
    }
}

public enum Ambience: String, Codable, CaseIterable, Sendable, Identifiable {
    case silent, stream, rain
    public var id: Self { self }
    public var title: String { rawValue.capitalized }
}

/// Everything the app keeps for a person. docs/storage.md describes the file.
public struct Library: Codable, Equatable, Sendable {
    public static let version = 2

    public private(set) var checkIns: [CheckIn]
    public private(set) var visits: Set<Visit> = []
    public private(set) var entries: [Entry] = []
    /// What is being written in the journal and not finished.
    public var draft: Entry?
    /// How the app greets the person, if they want it to.
    public var name = ""
    /// The people to pray for. Prayers.swift changes them.
    public internal(set) var prayers: [PrayerFor] = []
    public private(set) var bookmarks: [VerseRef: BookmarkColor] = [:]
    /// The bookmarks to learn by heart.
    public private(set) var learning: [LearningVerse] = []
    public var place = VerseRef("PSA", 23, 1)
    /// How many steps larger the Bible's text is, from 0 to 2.
    public var bibleTextSize = 0
    public var ambience = Ambience.stream
    public var prompt = 0
    /// The plan that is being read.
    public private(set) var plan: Plan?
    /// The place in each plan that was begun, by the plan's `id`.
    public private(set) var planPlaces: [String: PlanPlace] = [:]

    public init() { checkIns = TimeOfDay.allCases.map(CheckIn.starting) }

    // MARK: Check-ins

    public func checkIn(_ time: TimeOfDay) -> CheckIn {
        checkIns.first { $0.time == time } ?? .starting(time)
    }

    public mutating func update(_ checkIn: CheckIn) {
        if let index = checkIns.firstIndex(where: { $0.time == checkIn.time }) { checkIns[index] = checkIn }
    }

    public func visits(to time: TimeOfDay) -> Int { visits.count { $0.time == time } }
    public func isDone(_ time: TimeOfDay, on day: Day) -> Bool { visits.contains(Visit(day: day, time: time)) }

    /// Finishes a check-in, and says if its tree grew. It grows once a day.
    @discardableResult
    public mutating func finish(_ time: TimeOfDay, on day: Day) -> Bool {
        visits.insert(Visit(day: day, time: time)).inserted
    }

    /// The minute after midnight when a new day begins. The night belongs to the day before, so that
    /// the last check-in can wait until someone goes to bed. An early morning check-in moves it forward.
    public var dayStart: Int { max(0, min(4 * 60, checkIn(.morning).minute - 60)) }

    /// The day that a moment belongs to. Shortly after midnight it is still the day before.
    public func day(at date: Date, in calendar: Calendar) -> Day {
        let parts = calendar.dateComponents([.hour, .minute], from: date), day = Day(date, in: calendar)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0) < dayStart ? day.adding(-1, in: calendar) : day
    }

    /// How many minutes of the day are over at a minute after midnight.
    private func elapsed(at minute: Int) -> Int { (minute - dayStart + 24 * 60) % (24 * 60) }

    /// The check-ins from the start of the day to its end.
    public var ordered: [CheckIn] { checkIns.sorted { elapsed(at: $0.minute) < elapsed(at: $1.minute) } }

    /// The first check-in that is still to come today and isn't done. One that was missed stays quiet.
    public func next(after minute: Int, on day: Day) -> CheckIn? {
        ordered.first { elapsed(at: $0.minute) > elapsed(at: minute) && !isDone($0.time, on: day) }
    }

    /// The check-in to open the app with: the latest one whose time has come, or the next one when
    /// that is done.
    public func current(at minute: Int, on day: Day) -> TimeOfDay {
        let ordered = ordered, now = elapsed(at: minute)
        if let started = ordered.last(where: { elapsed(at: $0.minute) <= now + 60 }), !isDone(started.time, on: day) {
            return started.time
        }
        return (next(after: minute, on: day) ?? ordered.last ?? .starting(.night)).time
    }

    /// Makes the watch's library like the iPhone's. What the iPhone doesn't have yet stays. The names
    /// from `prayers` never go in here (`followPrayers`).
    public mutating func follow(_ snapshot: WatchSnapshot, waiting: [Handover]) {
        for checkIn in snapshot.checkIns { update(checkIn) }
        visits = Set(snapshot.visits.flatMap { time, days in days.map { Visit(day: $0, time: time) } })
        visits.formUnion(waiting.compactMap(\.visit))
        if waiting.allSatisfy({ $0.entry == nil }) { prompt = snapshot.prompt }
    }

    // MARK: Journal

    /// Adds or changes an entry. A blank new one is dropped.
    public mutating func save(_ entry: Entry) {
        if let index = entries.firstIndex(where: { $0.id == entry.id }) {
            entries[index] = entry
        } else if !entry.isBlank {
            entries.append(entry)
            entries.sort { $0.date > $1.date }
        }
    }

    /// Keeps the draft as an entry of now, if there is something in it.
    @discardableResult
    public mutating func finishDraft(at now: Date) -> Bool {
        guard let draft else { return false }
        self.draft = nil
        guard !draft.isBlank else { return false }
        save(Entry(
            id: draft.id, kind: draft.kind, title: draft.title, text: draft.text, date: now, recording: draft.recording,
            verse: draft.verse, mood: draft.mood, fact: draft.fact))
        return true
    }

    public mutating func delete(_ entry: Entry) { entries.removeAll { $0.id == entry.id } }

    /// The sound files that the journal still needs.
    public var recordings: Set<String> { Set((entries + [draft].compactMap(\.self)).compactMap(\.recording?.file)) }

    /// The recordings whose words aren't in their entry yet, the newest first.
    public var unwritten: [Recording] {
        ([draft].compactMap(\.self) + entries).compactMap(\.recording).filter { !$0.isWrittenOut }
    }

    public mutating func writeOut(_ words: String, of recording: Recording) {
        draft?.writeOut(words, of: recording)
        for index in entries.indices { entries[index].writeOut(words, of: recording) }
    }

    public mutating func delete(_ prayer: PrayerFor) { prayers.removeAll { $0.id == prayer.id } }

    // MARK: Bible

    /// Bookmarks a verse, or gives its bookmark another color.
    public mutating func bookmark(_ verse: VerseRef, _ color: BookmarkColor = .joy) { bookmarks[verse] = color }

    /// Removes a bookmark, and stops learning its verse.
    public mutating func removeBookmark(_ verse: VerseRef) {
        bookmarks[verse] = nil
        stopLearning(verse)
    }

    /// Starts to learn a verse, which is then a bookmark as well.
    public mutating func learn(_ verse: VerseRef, today: Day) {
        if bookmarks[verse] == nil { bookmark(verse) }
        if !learning.contains(where: { $0.ref == verse }) { learning.append(LearningVerse(ref: verse, today: today)) }
    }

    /// The bookmark stays.
    public mutating func stopLearning(_ verse: VerseRef) { learning.removeAll { $0.ref == verse } }

    public mutating func practiced(_ verse: VerseRef, remembered: Bool, on day: Day, in calendar: Calendar) {
        learn(verse, today: day)
        guard let index = learning.firstIndex(where: { $0.ref == verse }) else { return }
        learning[index].practiced(remembered: remembered, on: day, in: calendar)
    }

    /// The verse to practice: the one that has waited longest, if any is due.
    public func dueVerse(on day: Day) -> VerseRef? {
        learning.filter { $0.due <= day }.min { ($0.due, $0.ref) < ($1.due, $1.ref) }?.ref
    }

    // MARK: The reading plan

    /// Starts a plan, or goes on with it. A finished one starts again.
    public mutating func choose(_ plan: Plan) {
        self.plan = plan
        if planPlaces[plan.id]?.isFinished != false { planPlaces[plan.id] = PlanPlace(next: plan.start) }
    }

    /// Scripture goes back to a verse for the day. The place is kept.
    public mutating func stopPlan() {
        plan = nil
        for index in checkIns.indices { checkIns[index].followsPlan = false }
    }

    /// Goes on from another place in the plan.
    public mutating func goOn(from verse: VerseRef) {
        guard let plan, plan.index(of: verse) != nil else { return }
        planPlaces[plan.id] = PlanPlace(next: verse)
    }

    /// Moves the place on, after a reading from the plan.
    public mutating func read(_ passage: Passage, on day: Day) {
        guard let plan else { return }
        planPlaces[plan.id] = PlanPlace(next: plan.place(after: passage), last: passage, day: day)
    }

    /// Where the plan goes on. Nothing without a plan, or when it is finished.
    public var planNext: VerseRef? { plan.flatMap { planPlaces[$0.id]?.next } }
    public var hasFinishedPlan: Bool { plan != nil && planNext == nil }

    /// If a pause reads from the plan now.
    public func readsPlan(_ time: TimeOfDay) -> Bool {
        let checkIn = checkIn(time)
        return planNext != nil && checkIn.followsPlan && checkIn.steps.contains(.scripture)
    }

    /// How long a reading is: as long as Scripture in this pause, or in the first one that reads the plan.
    public func planMinutes(for time: TimeOfDay? = nil) -> Int {
        let following = plan == nil ? [] : ordered.filter { $0.followsPlan && $0.steps.contains(.scripture) }
        let checkIn = following.first { $0.time == time } ?? following.first
        return checkIn?.length(of: .scripture) ?? Practice.scripture.defaultMinutes
    }

    /// The next readings of the plan.
    public func planReadings(_ count: Int, minutes: Int) -> [PlanReading] {
        guard let plan, let planNext else { return [] }
        return plan.readings(from: planNext, count: count, minutes: minutes)
    }

    /// What was read last, when that was more than a few days ago.
    public func planReadingToRecall(on day: Day, in calendar: Calendar) -> PlanReading? {
        guard let place = plan.flatMap({ planPlaces[$0.id] }), let last = place.last, let read = place.day,
              day.number(in: calendar) - read.number(in: calendar) > 4,
              let chapter = Bible.chapter(last.first.book, last.first.chapter) else { return nil }
        let end = last.first.verse + last.count - 1
        let sections = chapter.readings(in: last.first.book, from: last.first.verse, minutes: 0)
            .filter { $0.passage.first.verse <= end }
        return sections.isEmpty ? nil : PlanReading(passage: last, blocks: sections.flatMap(\.blocks))
    }

    // MARK: Storage

    private enum CodingKeys: String, CodingKey {
        case version, name, checkIns, visits, entries, draft, prayers, bookmarks = "highlights", saved, learning, place, bibleTextSize, ambience, prompt, plan, planPlaces
    }

    public struct TooNew: Error, Equatable { public let version: Int }

    public init(from decoder: any Decoder) throws {
        self.init()
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let version = try values.decode(Int.self, forKey: .version)
        guard version <= Self.version else { throw TooNew(version: version) }
        for checkIn in try values.decodeIfPresent([CheckIn].self, forKey: .checkIns) ?? [] { update(checkIn) }
        visits = Set(try values.decodeIfPresent([Visit].self, forKey: .visits) ?? [])
        entries = try values.decodeIfPresent([Entry].self, forKey: .entries) ?? []
        draft = try values.decodeIfPresent(Entry.self, forKey: .draft)
        name = try values.decodeIfPresent(String.self, forKey: .name) ?? ""
        prayers = try values.decodeIfPresent([PrayerFor].self, forKey: .prayers) ?? []
        let marks = try values.decodeIfPresent([String: String].self, forKey: .bookmarks) ?? [:]
        for (verse, color) in marks {
            if let verse = VerseRef(verse), let color = BookmarkColor(rawValue: color) { bookmarks[verse] = color }
        }
        learning = try values.decodeIfPresent([LearningVerse].self, forKey: .learning) ?? []
        // Earlier versions kept saved verses and verses to learn apart from the colors.
        let saved = try values.decodeIfPresent([VerseRef].self, forKey: .saved) ?? []
        for verse in saved + learning.map(\.ref) where bookmarks[verse] == nil { bookmark(verse) }
        place = try values.decodeIfPresent(VerseRef.self, forKey: .place) ?? place
        bibleTextSize = try values.decodeIfPresent(Int.self, forKey: .bibleTextSize) ?? 0
        ambience = try values.decodeIfPresent(String.self, forKey: .ambience).flatMap(Ambience.init) ?? .stream
        prompt = try values.decodeIfPresent(Int.self, forKey: .prompt) ?? 0
        planPlaces = try values.decodeIfPresent([String: PlanPlace].self, forKey: .planPlaces) ?? [:]
        // A plan that a newer version of the app added is left out, not an error.
        if let id = try values.decodeIfPresent(String.self, forKey: .plan), let plan = Plan(id: id) {
            self.plan = plan
            if planPlaces[id] == nil { planPlaces[id] = PlanPlace(next: plan.start) }
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(Self.version, forKey: .version)
        try values.encode(checkIns, forKey: .checkIns)
        try values.encode(visits.sorted { ($0.day, $0.time.index) < ($1.day, $1.time.index) }, forKey: .visits)
        try values.encode(entries, forKey: .entries)
        try values.encodeIfPresent(draft, forKey: .draft)
        if !name.isEmpty { try values.encode(name, forKey: .name) }
        try values.encode(prayers, forKey: .prayers)
        try values.encode(
            Dictionary(uniqueKeysWithValues: bookmarks.map { ($0.key.description, $0.value.rawValue) }), forKey: .bookmarks)
        try values.encode(learning, forKey: .learning)
        try values.encode(place, forKey: .place)
        try values.encode(bibleTextSize, forKey: .bibleTextSize)
        try values.encode(ambience, forKey: .ambience)
        try values.encode(prompt, forKey: .prompt)
        try values.encodeIfPresent(plan?.id, forKey: .plan)
        if !planPlaces.isEmpty { try values.encode(planPlaces, forKey: .planPlaces) }
    }

    public static func decode(_ data: Data) throws -> Library {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(Library.self, from: data)
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        return try encoder.encode(self)
    }

    /// The journal and the prayers as a text that any app can read.
    public func markdown(date: (Date) -> String) -> String {
        var parts = ["# Oasis journal"]
        for entry in entries {
            let about = [date(entry.date), entry.mood?.title, entry.fact?.title].compactMap(\.self)
            var part = "## \(entry.name)\n\n\(about.joined(separator: " · "))"
            if let recording = entry.recording { part += "\n\n(A voice recording, \(recording.length))" }
            if !entry.text.isEmpty || entry.recording == nil { part += "\n\n\(entry.text)" }
            if let verse = entry.verse, let text = Bible.text(Passage(verse)) { part += "\n\n> \(text)\n> \(Bible.name(verse))" }
            parts.append(part)
        }
        if !prayers.isEmpty {
            let lines = prayers.flatMap { person in
                person.prayers.reversed().map { prayer in
                    "- " + [
                        person.name, prayer.ask.isEmpty ? nil : ": \(prayer.ask)",
                        prayer.outcome.map { $0 == .answered ? " (answered)" : " (at rest)" }, prayer.note.map { ". \($0)" },
                    ].compactMap(\.self).joined()
                }
            }
            parts.append("## Praying for\n\n" + lines.joined(separator: "\n"))
        }
        if !bookmarks.isEmpty {
            parts.append("## Bookmarks\n\n" + bookmarks.keys.sorted().map { "- \(Bible.name($0))" }.joined(separator: "\n"))
        }
        return parts.joined(separator: "\n\n") + "\n"
    }
}

/// A notification that comes every day at the same time.
public struct Reminder: Equatable, Sendable, Identifiable {
    public let id: String
    public let hour: Int
    public let minute: Int
    public let title: String
    public let body: String

    public static func all(for checkIns: [CheckIn]) -> [Reminder] {
        checkIns.filter(\.reminds).map { checkIn in
            Reminder(
                id: "check-in.\(checkIn.time.rawValue)", hour: checkIn.minute / 60, minute: checkIn.minute % 60,
                title: checkIn.time.title, body: nudge(checkIn.time))
        }
    }

    /// An invitation to begin. It never says what is in the pause or how long it takes.
    private static func nudge(_ time: TimeOfDay) -> String {
        switch time {
        case .morning: "Good morning. Your oasis is waiting."
        case .midday: "Come up for air."
        case .evening: "Come and sit down for a moment."
        case .night: "Let the day go. Come and rest."
        }
    }
}
