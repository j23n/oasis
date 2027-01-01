import Foundation
import Testing
@testable import OasisCore

@Suite struct PlanTests {
    private func mark(from verse: VerseRef, _ count: Int = 1, minutes: Int = 3) throws -> [PlanReading] {
        try #require(Plan(book: "MRK")).readings(from: verse, count: count, minutes: minutes)
    }

    @Test func cutsAtTheHeadings() throws {
        let readings = try mark(from: VerseRef("MRK", 4, 1), 3)
        #expect(readings.map { Bible.name($0.passage) } == ["Mark 4:1–20", "Mark 4:21–41", "Mark 5:1–20"])
        #expect(readings.map(\.title) == ["The Parable of the Sower", "The Lesson of the Lamp", "The Demons and the Pigs"])
        #expect(readings[0].headings.count == 3)
        #expect(readings[0].start.hasPrefix("Once again Jesus began to teach"))
        #expect(!readings[0].body.contains(.heading("The Parable of the Sower")))
        #expect(readings[0].body.count == readings[0].blocks.count - 1)
    }

    @Test func shorterScriptureMeansShorterReadings() throws {
        let short = try mark(from: VerseRef("MRK", 4, 1), minutes: 1)[0]
        #expect(short.passage.first == VerseRef("MRK", 4, 1))
        #expect(short.passage.count < 20)
        let counts = [2, 3, 5].map { Plan.counts(minutes: $0)["MRK"] }
        #expect(counts == [60, 41, 27])
    }

    /// Whatever the length, every verse of the Bible is read once, and no reading is empty.
    @Test(arguments: [1, 3, 30]) func leavesNothingOut(_ minutes: Int) {
        for book in Bible.books {
            for chapter in Bible.chapters(of: book.id) {
                let readings = chapter.readings(in: book.id, minutes: minutes)
                #expect(readings.flatMap(\.blocks) == chapter.blocks, "\(book.name) \(chapter.number)")
                #expect(readings.first?.passage.first.verse == 1)
                #expect(readings.allSatisfy { $0.body.filter(isVerse) == $0.blocks.filter(isVerse) })
                #expect(readings.allSatisfy { !$0.start.isEmpty && !$0.headings.isEmpty })
                // None begins inside a verse.
                let numbers = chapter.verses.map(\.number)
                #expect(zip(readings, readings.dropFirst()).allSatisfy { one, two in
                    numbers.first { $0 > one.passage.verses.last!.verse } == two.passage.first.verse
                }, "\(book.name) \(chapter.number)")
            }
        }
    }

    private func isVerse(_ block: Chapter.Block) -> Bool { if case .verse = block { true } else { false } }

    @Test func namesAPartOfPsalm119() throws {
        let readings = try #require(Plan(book: "PSA")).readings(from: VerseRef("PSA", 119, 9), count: 1, minutes: 1)
        #expect(readings.first?.title == "BETH")
    }

    @Test func namesAPsalmThatBeginsABook() throws {
        let readings = try #require(Plan(book: "PSA")).readings(from: VerseRef("PSA", 42, 1), count: 1, minutes: 3)
        #expect(readings.first?.title == "As the Deer Pants for the Water")
        #expect(readings.first?.body.first == .title("For the choirmaster. A Maskil of the sons of Korah."))
    }

    @Test func goesFromChapterToChapter() throws {
        let plan = try #require(Plan(book: "MRK"))
        #expect(plan.place(after: Passage("MRK", 4, 1, through: 20)) == VerseRef("MRK", 4, 21))
        #expect(plan.place(after: Passage("MRK", 4, 21, through: 41)) == VerseRef("MRK", 5, 1))
        #expect(plan.place(after: Passage("MRK", 16, 9, through: 20)) == nil)
        #expect(Plan.gospels.place(after: Passage("MRK", 16, 9, through: 20)) == VerseRef("LUK", 1, 1))
        #expect(plan.place(after: Passage("LUK", 1, 1)) == nil)
    }

    @Test func longPlansHaveEveryChapterOnce() {
        #expect(Plan.gospels.chapters.count == 89)
        #expect(Plan.newTestament.chapters.count == 260)
        #expect(Plan.bible.chapters.count == 1189)
        #expect(Set(Plan.mixed.chapters) == Set(Plan.bible.chapters) && Plan.mixed.chapters.count == 1189)
    }

    @Test func theMixKeepsEachBookInOrder() {
        let mixed = Plan.mixed.chapters
        for book in Bible.books {
            #expect(mixed.filter { $0.book == book.id }.map(\.chapter) == Array(1...book.chapters), "\(book.name)")
        }
        let wisdom: Set = ["JOB", "PSA", "PRO", "ECC", "SNG"]
        #expect(mixed.prefix(12).contains { wisdom.contains($0.book) })
        #expect(mixed.prefix(12).contains { $0.book == "MAT" } && mixed.prefix(12).contains { $0.book == "GEN" })
    }

    @Test func findsAPlanAgain() {
        for plan in Plan.short + Plan.long { #expect(Plan(id: plan.id) == plan) }
        #expect(Plan(id: "RUT")?.title == "Ruth")
        #expect(Plan(id: "a-plan-from-later") == nil)
        #expect(Plan(book: "MRK")?.suggestions.map(\.id) == ["LUK", "PSA"])
    }

    // MARK: In the library

    private func following(_ times: TimeOfDay...) throws -> Library {
        var library = Library()
        for time in times {
            var checkIn = library.checkIn(time)
            checkIn.followsPlan = true
            library.update(checkIn)
        }
        library.choose(try #require(Plan(book: "MRK")))
        return library
    }

    @Test func theSecondPauseGoesOnWhereTheFirstStopped() throws {
        var library = try following(.morning, .evening)
        #expect(library.readsPlan(.morning) && library.readsPlan(.evening) && !library.readsPlan(.midday))
        let first = library.planReadings(1, minutes: 2)[0]
        library.read(first.passage, on: today)
        let second = library.planReadings(1, minutes: 2)[0]
        #expect(second.passage.first == library.plan?.place(after: first.passage))
        #expect(second.passage.first > first.passage.first)
    }

    @Test func followsTheLengthOfThePause() throws {
        var library = try following(.morning, .evening)
        var evening = library.checkIn(.evening)
        evening.change(.scripture, longer: true)
        library.update(evening)
        #expect(library.planMinutes(for: .evening) == 3)
        #expect(library.planMinutes(for: .midday) == 2 && library.planMinutes() == 2)
        evening.remove(.scripture)
        library.update(evening)
        #expect(!library.readsPlan(.evening))
        var morning = library.checkIn(.morning)
        morning.change(.scripture, longer: true)
        library.update(morning)
        library.read(Passage("MRK", 16, 9, through: 20), on: today)
        #expect(library.hasFinishedPlan && library.planMinutes() == 3, "What could come next is counted the same way.")
    }

    @Test func keepsThePlaceOfEachPlan() throws {
        var library = try following(.morning)
        library.goOn(from: VerseRef("MRK", 4, 1))
        library.choose(.newTestament)
        #expect(library.planNext == VerseRef("MAT", 1, 1))
        library.goOn(from: VerseRef("GEN", 1, 1))
        #expect(library.planNext == VerseRef("MAT", 1, 1), "Genesis isn't in this plan.")
        library.stopPlan()
        #expect(library.planNext == nil && !library.hasFinishedPlan && !library.readsPlan(.morning))
        library.choose(try #require(Plan(book: "MRK")))
        #expect(library.planNext == VerseRef("MRK", 4, 1))
        #expect(!library.readsPlan(.morning), "A pause reads a plan only when someone chose that.")
    }

    @Test func finishesAndStartsAgain() throws {
        var library = try following(.morning)
        library.read(Passage("MRK", 16, 9, through: 20), on: today)
        #expect(library.hasFinishedPlan && library.planNext == nil && !library.readsPlan(.morning))
        #expect(library.planReadings(1, minutes: 3).isEmpty)
        #expect(try Library.decode(library.encoded()) == library)
        library.choose(try #require(Plan(book: "MRK")))
        #expect(library.planNext == VerseRef("MRK", 1, 1) && library.readsPlan(.morning))
    }

    @Test func recallsTheLastReadingAfterAWhile() throws {
        var library = try following(.morning)
        library.read(Passage("MRK", 3, 20, through: 35), on: today)
        #expect(library.planReadingToRecall(on: today.adding(4, in: calendar), in: calendar) == nil)
        let last = library.planReadingToRecall(on: today.adding(14, in: calendar), in: calendar)
        #expect(last?.passage == Passage("MRK", 3, 20, through: 35))
        #expect(last?.headings == ["A House Divided", "The Unpardonable Sin", "Jesus’ Mother and Brothers"])
        library.goOn(from: VerseRef("MRK", 9, 1))
        #expect(library.planReadingToRecall(on: today.adding(14, in: calendar), in: calendar) == nil)
    }

    @Test func opensAFileWithoutAPlan() throws {
        let before = try Library.decode(Data(#"{"version":1,"checkIns":[{"time":"morning","minute":400,"steps":["scripture"]}]}"#.utf8))
        #expect(before.plan == nil && !before.checkIn(.morning).followsPlan)
        let later = try Library.decode(Data(#"{"version":1,"plan":"a-plan-from-later"}"#.utf8))
        #expect(later.plan == nil)
        let begun = try Library.decode(Data(#"{"version":1,"plan":"MRK"}"#.utf8))
        #expect(begun.planNext == VerseRef("MRK", 1, 1))
    }
}
