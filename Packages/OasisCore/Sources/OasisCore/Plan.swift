import Foundation

/// What a plan reads at one time: one or more sections of a chapter, cut at the Bible text's own headings.
public struct PlanReading: Equatable, Sendable {
    public let passage: Passage
    public let blocks: [Chapter.Block]

    public var headings: [String] {
        // Psalm 119 also has the Hebrew letter above each part, and the Psalms say where their five books begin.
        blocks.compactMap { if case .heading(let text) = $0, text.count > 1, !text.hasPrefix("BOOK ") { text } else { nil } }
    }

    /// The first heading, or the name of the passage.
    public var title: String { headings.first ?? Bible.name(passage) }

    /// The blocks under the title.
    public var body: [Chapter.Block] {
        guard let index = blocks.firstIndex(of: .heading(title)) else { return blocks }
        return Array(blocks[(index + 1)...])
    }

    /// The first verse, to look forward to.
    public var start: String {
        for case .verse(let verse) in blocks { return verse.plain }
        return ""
    }
}

extension Chapter {
    /// How much someone reads in a minute, without hurry.
    static let wordsPerMinute = 150

    /// The parts that begin with a heading. A verse that a heading interrupts stays whole.
    var sections: [[Block]] {
        var sections: [[Block]] = [[]], hasVerse = false
        for (index, block) in blocks.enumerated() {
            if case .verse = block {
                hasVerse = true
            } else if hasVerse {
                for case .verse(let next) in blocks[index...] {
                    if !next.continues {
                        sections.append([])
                        hasVerse = false
                    }
                    break
                }
            }
            sections[sections.count - 1].append(block)
        }
        return sections
    }

    /// The chapter in readings of about so many minutes. It starts with the section that holds `verse`.
    /// A section that takes longer stays whole.
    func readings(in book: String, from verse: Int = 1, minutes: Int) -> [PlanReading] {
        let limit = minutes * Self.wordsPerMinute
        var readings: [[Block]] = [], words = 0
        for section in sections {
            let verses = section.compactMap { if case .verse(let verse) = $0 { verse } else { nil } }
            guard let last = verses.last, last.number >= verse else { continue }
            let count = verses.reduce(0) { $0 + $1.text.split(whereSeparator: \.isWhitespace).count }
            if !readings.isEmpty, words + count <= limit {
                readings[readings.count - 1] += section
                words += count
            } else {
                readings.append(section)
                words = count
            }
        }
        return readings.compactMap { blocks in
            let numbers = blocks.compactMap { if case .verse(let verse) = $0 { verse.number } else { nil } }
            guard let first = numbers.first, let last = numbers.last else { return nil }
            return PlanReading(passage: Passage(book, number, first, through: last), blocks: blocks)
        }
    }
}

/// Chapters to read one after the other. It has no dates, so nobody can fall behind.
public struct Plan: Equatable, Sendable, Identifiable {
    public struct Place: Hashable, Sendable {
        public let book: String
        public let chapter: Int
    }

    /// Stored, so it never changes. A plan of one book has the book's code.
    public let id: String
    /// "The four Gospels"
    public let title: String
    /// "the four Gospels", inside a sentence
    public let name: String
    public let about: String
    public let chapters: [Place]

    init(_ id: String, _ title: String, name: String? = nil, about: String, chapters: [Place]) {
        self.id = id
        self.title = title
        self.name = name ?? title
        self.about = about
        self.chapters = chapters
    }

    /// The books it reads from, in the Bible's order.
    public var books: [Book] {
        let ids = Set(chapters.map(\.book))
        return Bible.books.filter { ids.contains($0.id) }
    }

    public var start: VerseRef { VerseRef(chapters[0].book, chapters[0].chapter, 1) }

    // MARK: The plans

    public static let gospels = Plan(
        "gospels", "The four Gospels", name: "the four Gospels", about: "Matthew, Mark, Luke and John",
        chapters: all(in: Bible.books.filter { ["MAT", "MRK", "LUK", "JHN"].contains($0.id) }))
    public static let newTestament = Plan(
        "new-testament", "New Testament", name: "the New Testament", about: "Matthew to Revelation",
        chapters: all(in: Bible.books.dropFirst(Bible.firstOfNewTestament)))
    public static let bible = Plan(
        "bible", "The whole Bible", name: "the whole Bible", about: "Genesis to Revelation", chapters: all(in: Bible.books))
    /// Every chapter once, from three places in turn, so that the long books have company.
    public static let mixed = Plan(
        "bible-mixed", "The whole Bible, mixed", name: "the whole Bible",
        about: "Old Testament, Psalms and wisdom, and New Testament in turn", chapters: mix())

    public static let short = ["MRK", "PHP", "PSA"].compactMap(Plan.init(book:))
    public static let long = [gospels, newTestament, bible, mixed]

    /// One book.
    public init?(book id: String) {
        guard let book = Bible.book(id) else { return nil }
        let about = switch id {
        case "MRK": "The shortest Gospel"
        case "LUK": "The story of Jesus, told at more length"
        case "PHP": "A short, warm letter"
        case "PSA": "One at a time"
        default: book.chapters == 1 ? "1 chapter" : "\(book.chapters) chapters"
        }
        self.init(id, book.name, about: about, chapters: Self.all(in: [book]))
    }

    public init?(id: String) {
        guard let plan = Self.long.first(where: { $0.id == id }) ?? Plan(book: id) else { return nil }
        self = plan
    }

    /// What could follow this one.
    public var suggestions: [Plan] {
        ["MRK", "LUK", "PSA", "PHP", "JHN"].filter { $0 != id }.prefix(2).compactMap(Plan.init(book:))
    }

    private static func all(in books: some Sequence<Book>) -> [Place] {
        books.flatMap { book in (1...book.chapters).map { Place(book: book.id, chapter: $0) } }
    }

    private static func mix() -> [Place] {
        let wisdom = ["JOB", "PSA", "PRO", "ECC", "SNG"], split = Bible.firstOfNewTestament
        let tracks = [
            all(in: Bible.books.prefix(split).filter { !wisdom.contains($0.id) }),
            all(in: Bible.books.filter { wisdom.contains($0.id) }),
            all(in: Bible.books.dropFirst(split)),
        ]
        // Each track is spread evenly, so that all three end together.
        var spread: [(at: Double, track: Int, place: Place)] = []
        for (track, places) in tracks.enumerated() {
            for (index, place) in places.enumerated() {
                spread.append((at: (Double(index) + 0.5) / Double(places.count), track: track, place: place))
            }
        }
        return spread.sorted { ($0.at, $0.track) < ($1.at, $1.track) }.map(\.place)
    }

    // MARK: Reading

    /// Where a chapter stands in the plan.
    public func index(of verse: VerseRef) -> Int? {
        chapters.firstIndex { $0.book == verse.book && $0.chapter == verse.chapter }
    }

    /// The readings that come next, across chapters. Fewer at the end of the plan.
    public func readings(from verse: VerseRef, count: Int, minutes: Int) -> [PlanReading] {
        guard let index = index(of: verse) else { return [] }
        var found: [PlanReading] = [], first = verse.verse, open = "", book: [Chapter] = []
        for place in chapters[index...] {
            guard found.count < count else { break }
            if open != place.book { (open, book) = (place.book, Bible.chapters(of: place.book)) }
            guard let chapter = book.first(where: { $0.number == place.chapter }) else { continue }
            found += chapter.readings(in: place.book, from: first, minutes: minutes)
            first = 1
        }
        return Array(found.prefix(count))
    }

    /// Where to go on after a passage, or nothing at the end of the plan.
    public func place(after passage: Passage) -> VerseRef? {
        guard let index = index(of: passage.first), let last = passage.verses.last else { return nil }
        let rest = Bible.chapter(last.book, last.chapter)?.verses.first { $0.number > last.verse }
        if let rest { return VerseRef(last.book, last.chapter, rest.number) }
        guard index + 1 < chapters.count else { return nil }
        return VerseRef(chapters[index + 1].book, chapters[index + 1].chapter, 1)
    }

    /// How many readings each book has. It reads the whole Bible, so call it away from the main actor.
    public static func counts(minutes: Int) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: Bible.books.map { book in
            (book.id, Bible.chapters(of: book.id).reduce(0) { $0 + $1.readings(in: book.id, minutes: minutes).count })
        })
    }
}

/// Where someone is in a plan. It keeps no count of days.
public struct PlanPlace: Codable, Equatable, Sendable {
    /// Nothing when the plan is finished.
    public internal(set) var next: VerseRef?
    /// What was read last, and on which day, to offer it again after a while.
    public internal(set) var last: Passage?
    public internal(set) var day: Day?

    public var isFinished: Bool { next == nil }
}
