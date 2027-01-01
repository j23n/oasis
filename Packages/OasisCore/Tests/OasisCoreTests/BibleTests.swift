import Foundation
import Testing
@testable import OasisCore

@Suite struct BibleTests {
    static let search = BibleSearch()

    @Test func holdsTheWholeBible() {
        #expect(Bible.books.count == 66)
        #expect(Bible.books.map(\.chapters).reduce(0, +) == 1189)
        #expect(Self.search.count == 31_086)
        #expect(Bible.books[Bible.firstOfNewTestament].name == "Matthew")
    }

    @Test func everyChapterIsThereInOrder() {
        for book in Bible.books {
            let chapters = Bible.chapters(of: book.id)
            #expect(chapters.map(\.number) == Array(1...book.chapters), "\(book.name)")
            for chapter in chapters {
                let numbers = chapter.verses.filter { !$0.continues }.map(\.number)
                #expect(numbers.first == 1 && zip(numbers, numbers.dropFirst()).allSatisfy { $0 < $1 }, "\(book.name) \(chapter.number)")
                #expect(chapter.verses.allSatisfy { !$0.text.isEmpty && !$0.text.contains("\\") && !$0.text.contains("⏎") })
            }
        }
    }

    @Test func readsAPsalm() throws {
        let psalm = try #require(Bible.chapter("PSA", 23))
        #expect(psalm.blocks.prefix(2) == [.heading("The LORD Is My Shepherd"), .title("A Psalm of David.")])
        #expect(psalm.verses[0].text == "The LORD is my shepherd;\n\tI shall not want.")
        #expect(psalm.verses.count == 6)
        #expect(Bible.text(Passage("JHN", 11, 35)) == "Jesus wept.")
        #expect(Bible.name(Passage("PSA", 23, 1, through: 3)) == "Psalm 23:1–3")
        #expect(Bible.name(VerseRef("1CO", 13, 4)) == "1 Corinthians 13:4")
    }

    @Test func hidesQuotationMarksWithoutAPartner() {
        #expect(Bible.text(Passage("JHN", 16, 33))?.hasSuffix("I have overcome the world!") == true)
        #expect(Bible.text(Passage("NUM", 6, 24)) == "May the LORD bless you and keep you;")
        #expect(Bible.text(Passage("MAT", 5, 48)) == "Be perfect, therefore, as your heavenly Father is perfect.")
        // Pairs and apostrophes stay.
        #expect(Bible.text(Passage("JHN", 6, 20)) == "But Jesus spoke up: “It is I; do not be afraid.”")
        #expect(Bible.text(Passage("PSA", 24, 1))?.hasPrefix("The earth is the LORD’s, and") == true)
        #expect(Bible.pairedQuotes("the sons’ share, he said, ‘Go.’”") == "the sons’ share, he said, ‘Go.’")
        // The Bible's own pages keep every mark.
        #expect(Bible.chapter("JHN", 16)?.text(of: 33)?.hasSuffix("world!”") == true)
    }

    @Test func aHeadingCanInterruptAVerse() throws {
        let chapter = try #require(Bible.chapter("SNG", 1))
        #expect(chapter.verses.contains { $0.continues })
        #expect(chapter.text(of: 4)?.contains("We will rejoice") == true)
    }

    @Test func dailyLightHasEveryDay() throws {
        #expect(DailyLight.entries.count == 366)
        var chapters: [String: [Chapter]] = [:]
        for (day, entry) in DailyLight.entries {
            for passage in [entry.morning, entry.evening] {
                let book = passage.first.book
                let found = chapters[book] ?? Bible.chapters(of: book)
                chapters[book] = found
                let chapter = found.first { $0.number == passage.first.chapter }
                #expect(passage.verses.allSatisfy { chapter?.text(of: $0.verse) != nil }, "\(day): \(Bible.name(passage))")
            }
        }
        let leapDay = try #require(calendar.date(from: DateComponents(year: 2028, month: 2, day: 29, hour: 12)))
        #expect(DailyLight.entry(on: Day(leapDay, in: calendar), in: calendar) != nil)
    }

    @Test func aDayHasAMorningAndAnEveningVerse() throws {
        let date = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 12)))
        func readings(_ calendar: Calendar) -> [Passage] {
            TimeOfDay.allCases.map { Content.reading(for: $0, on: Day(date, in: calendar), in: calendar) }
        }
        let morning = Passage("PHP", 3, 13, through: 14), evening = Passage("DEU", 31, 8)
        #expect(readings(calendar) == [morning, morning, evening, evening])
        var islamic = Calendar(identifier: .islamicCivil)
        islamic.timeZone = calendar.timeZone
        #expect(readings(islamic) == [morning, morning, evening, evening])
    }

    /// The guides quote the Bible, so the words have to be the translation's.
    @Test func theGuidesQuoteTheTranslation() {
        #expect(Bible.text(Passage("PSA", 23, 2))?.contains("He leads me beside quiet waters.") == true)
        #expect(Bible.text(Passage("PSA", 118, 24))?.hasPrefix("This is the day that the LORD has made") == true)
        #expect(Bible.text(Passage("PSA", 4, 8))?.hasPrefix("I will lie down and sleep in peace") == true)
    }

    @Test func searches() {
        #expect(Self.search.find("quiet waters").first?.ref == VerseRef("PSA", 23, 2))
        #expect(Self.search.find("Jesus wept").first?.ref == VerseRef("JHN", 11, 35))
        #expect(Self.search.find("shepherd want").contains { $0.ref == VerseRef("PSA", 23, 1) })
        #expect(Self.search.find("x").isEmpty)
        #expect(Self.search.find("love").count == 100)
    }

    @Test(arguments: [
        ("Psalm 23", VerseRef("PSA", 23, 1)), ("john 3:16", VerseRef("JHN", 3, 16)), ("1 cor 13", VerseRef("1CO", 13, 1)),
        ("1John 4:7", VerseRef("1JN", 4, 7)), ("song of solomon 2", VerseRef("SNG", 2, 1)), ("php 4.6", VerseRef("PHP", 4, 6)),
    ])
    func findsPlaces(_ query: String, _ place: VerseRef) {
        #expect(BibleSearch.place(query) == place)
    }

    @Test func knowsWhatIsNotAPlace() {
        #expect(BibleSearch.place("psalm 151") == nil)
        #expect(BibleSearch.place("quiet waters") == nil)
        #expect(BibleSearch.place("j 3") == nil)
    }
}
