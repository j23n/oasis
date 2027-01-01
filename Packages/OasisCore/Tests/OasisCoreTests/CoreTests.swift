import Foundation
import Testing
@testable import OasisCore

let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 3600)!
    return calendar
}()
let now = Date(timeIntervalSince1970: 1_798_400_000)
var today: Day { Day(now, in: calendar) }

@Suite struct CheckInTests {
    @Test func startsWithBreathButDoesNotLockIt() {
        var checkIn = CheckIn.starting(.midday)
        #expect(checkIn.steps.first == .breathe)
        checkIn.moveUp(.scripture)
        #expect(checkIn.steps == [.scripture, .breathe, .silence, .gratitude])
        checkIn.remove(.breathe)
        #expect(checkIn.steps == [.scripture, .silence, .gratitude])
        checkIn.add(.breathe)
        checkIn.add(.breathe)
        #expect(checkIn.steps == [.scripture, .silence, .gratitude, .breathe])
    }

    @Test func keepsOneStep() {
        var checkIn = CheckIn(time: .evening, minute: 0, steps: [.prayer])
        checkIn.remove(.prayer)
        #expect(checkIn.steps == [.prayer])
        checkIn.moveUp(.prayer)
        #expect(checkIn.steps == [.prayer])
    }

    @Test func lengthsStopAtTheEnds() {
        var checkIn = CheckIn.starting(.midday)
        #expect(checkIn.total == 7)
        checkIn.change(.breathe, longer: false)
        #expect(checkIn.length(of: .breathe) == 1)
        for _ in 0..<20 { checkIn.change(.silence, longer: true) }
        #expect(checkIn.length(of: .silence) == 30)
        #expect(!checkIn.canChange(.silence, longer: true))
        #expect(checkIn.total == 34)
    }

    @Test func timesStayInTheDay() {
        var checkIn = CheckIn.starting(.night)
        checkIn.shift(by: 600)
        #expect(checkIn.minute == 1439)
        checkIn.shift(by: -5000)
        #expect(checkIn.minute == 0)
    }

    @Test func leavesOutStepsItDoesNotKnow() throws {
        let json = #"{"time":"morning","minute":400,"steps":["dance","silence"],"minutes":{"dance":4,"silence":99}}"#
        let checkIn = try JSONDecoder().decode(CheckIn.self, from: Data(json.utf8))
        #expect(checkIn.steps == [.silence])
        #expect(checkIn.length(of: .silence) == 30)
    }
}

@Suite struct TimingTests {
    @Test func clockKeepsItsTimeWhilePaused() {
        var clock = StepClock(minutes: 3)
        #expect(clock.label(at: now) == "3:00")
        clock.start(at: now)
        #expect(clock.label(at: now + 3) == "2:57")
        clock.pause(at: now + 10)
        #expect(clock.left(at: now + 500) == 170)
        clock.start(at: now + 500)
        #expect(clock.end(at: now + 500) == now + 670)
        #expect(clock.isOver(at: now + 670))
        #expect(clock.label(at: now + 9000) == "0:00")
        #expect(clock.gentleLabel(at: now + 9000) == "No rush")
    }

    @Test func breathTakesTenSeconds() {
        #expect(Breath(at: 0).isIn)
        #expect(Breath(at: 0).fullness == 0)
        #expect(abs(Breath(at: 4).fullness - 1) < 0.001)
        #expect(!Breath(at: 4).isIn)
        #expect(Breath(at: 10).isIn)
        #expect((0..<100).allSatisfy { (0...1).contains(Breath(at: Double($0) / 7).fullness) })
    }

    @Test func sessionUsesTheChosenLengths() {
        var checkIn = CheckIn.starting(.midday)
        checkIn.change(.silence, longer: true)
        var session = Session(checkIn: checkIn, now: now)
        #expect(session.step == .breathe && session.clock.isRunning)
        session.advance(at: now)
        session.advance(at: now)
        #expect(session.step == .silence)
        #expect(!session.clock.isRunning)
        #expect(session.clock.length == 240)
        session.advance(at: now)
        #expect(session.isLast)
        session.advance(at: now)
        #expect(session.step == .gratitude)
    }

    @Test func advancesOnlyWhenAsked() {
        let checkIn = CheckIn(time: .night, minute: 0, steps: [.breathe, .silence, .gratitude])
        var session = Session(checkIn: checkIn, now: now)
        #expect(session.step == .breathe && session.clock.isRunning)
        #expect(session.clock.isOver(at: now + 60))
        #expect(session.step == .breathe)
        session.advance(at: now + 60)
        #expect(session.step == .silence && !session.clock.isRunning)
        session.clock.start(at: now + 60)
        session.advance(at: now + 120)
        #expect(session.step == .gratitude && session.clock.isRunning)
    }
}

@Suite struct DayTests {
    @Test func countsDays() {
        #expect(today.description == "2026-12-27")
        #expect(today.adding(5, in: calendar).description == "2027-01-01")
        #expect(today.adding(1, in: calendar).number(in: calendar) == today.number(in: calendar) + 1)
        #expect(today < today.adding(1, in: calendar))
    }
}

@Suite struct TreeTests {
    @Test(arguments: Tree.allCases) func everyVisitMakesItTaller(_ tree: Tree) {
        let heights = (0...Growth.full).map { tree.height(visits: $0) }
        #expect(zip(heights, heights.dropFirst()).allSatisfy { $0 < $1 })
        #expect(tree.height(visits: 500) == heights.last)
        #expect(heights[0] > 20 && heights[Growth.full] < 330)
    }

    @Test func thePalmIsTheTallest() {
        #expect(Tree.allCases.max { $0.height(visits: 60) < $1.height(visits: 60) } == .palm)
    }
}

@Suite struct LibraryTests {
    @Test func growsOnceADay() {
        var library = Library()
        let grew = [today, today, today.adding(1, in: calendar)].map { library.finish(.midday, on: $0) }
        #expect(grew == [true, false, true])
        #expect(library.visits(to: .midday) == 2)
        #expect(library.visits(to: .night) == 0)
    }

    @Test func opensWithTheRightCheckIn() {
        var library = Library()
        #expect(library.current(at: 5 * 60, on: today) == .morning)
        #expect(library.current(at: 6 * 60 + 10, on: today) == .morning)
        #expect(library.current(at: 13 * 60, on: today) == .midday)
        library.finish(.midday, on: today)
        #expect(library.current(at: 13 * 60, on: today) == .evening)
        #expect(library.next(after: 5 * 60, on: today)?.time == .morning)
        #expect(library.next(after: 17 * 60, on: today)?.time == .evening, "A missed one isn't next.")
        #expect(library.next(after: 22 * 60, on: today) == nil)
        library.finish(.night, on: today)
        #expect(library.current(at: 23 * 60, on: today) == .night)
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
        calendar.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))!
    }

    @Test func keepsTheNightInTheDayBefore() {
        var library = Library()
        let eve = library.day(at: date(1, 21, 0), in: calendar)
        #expect(library.day(at: date(2, 0, 20), in: calendar) == eve)
        #expect(library.day(at: date(2, 3, 59), in: calendar) == eve)
        #expect(library.day(at: date(2, 4, 0), in: calendar) == eve.adding(1, in: calendar))
        #expect(library.day(at: date(1, 2, 0), in: calendar).description == "2026-12-31")

        #expect(library.current(at: 20, on: eve) == .night)
        #expect(library.current(at: 3 * 60 + 59, on: eve) == .night)
        library.finish(.night, on: library.day(at: date(2, 0, 20), in: calendar))
        #expect(library.isDone(.night, on: eve) && library.current(at: 40, on: eve) == .night)
        #expect(library.next(after: 40, on: eve) == nil, "The missed ones stay quiet.")

        let morning = library.day(at: date(2, 4, 0), in: calendar)
        #expect(library.current(at: 4 * 60, on: morning) == .morning)
        #expect(!library.isDone(.night, on: morning) && library.current(at: 22 * 60, on: morning) == .night)
    }

    @Test func turnsTheDayBeforeAnEarlyMorning() {
        var library = Library()
        library.update(CheckIn(time: .morning, minute: 4 * 60 + 15, steps: [.breathe]))
        #expect(library.dayStart == 3 * 60 + 15)
        #expect(library.current(at: 3 * 60 + 14, on: today) == .night)
        #expect(library.current(at: 3 * 60 + 15, on: today) == .morning)
        library.update(CheckIn(time: .morning, minute: 10, steps: [.breathe]))
        #expect(library.dayStart == 0)
    }

    @Test func keepsACheckInAfterMidnightLast() {
        var library = Library()
        library.update(CheckIn(time: .night, minute: 30, steps: [.breathe]))
        #expect(library.ordered.map(\.time) == TimeOfDay.allCases)
        #expect(library.next(after: 23 * 60, on: today)?.time == .night)
        #expect(library.current(at: 45, on: today) == .night)
    }

    @Test func survivesBeingStored() throws {
        var library = Library()
        var midday = library.checkIn(.midday)
        midday.change(.silence, longer: true)
        midday.speaks = true
        library.update(midday)
        library.finish(.midday, on: today)
        library.save(Entry(title: "What made you glad today?", text: "The walk home.", date: now, verse: VerseRef("PSA", 23, 2)))
        library.pray(for: "Ruth")
        library.bookmark(VerseRef("PSA", 23, 3), .peace)
        library.bookmark(VerseRef("JHN", 3, 16))
        library.learn(VerseRef("PSA", 23, 1), today: today)
        library.ambience = .rain
        midday.followsPlan = true
        library.update(midday)
        library.choose(.gospels)
        library.read(Passage("MAT", 1, 1, through: 17), on: today)
        #expect(try Library.decode(library.encoded()) == library)
    }

    @Test func refusesAFileFromANewerApp() throws {
        #expect(throws: Library.TooNew(version: 9)) { try Library.decode(Data(#"{"version":9}"#.utf8)) }
        #expect(try Library.decode(Data(#"{"version":1,"highlights":{"PSA.1.1":"glitter","PSA.1.2":"joy"}}"#.utf8)).bookmarks.count == 1)
    }

    @Test func turnsEarlierVersesIntoBookmarks() throws {
        let file = #"{"version":1,"highlights":{"PSA.23.3":"peace"},"saved":["PSA.23.3","JHN.3.16"],"learning":[{"ref":"PSA.46.10","level":2,"due":"2026-06-01"}]}"#
        let library = try Library.decode(Data(file.utf8))
        #expect(library.bookmarks == [VerseRef("PSA", 23, 3): .peace, VerseRef("JHN", 3, 16): .joy, VerseRef("PSA", 46, 10): .joy])
        #expect(library.learning.map(\.level) == [2])
        #expect(try Library.decode(library.encoded()) == library)
    }

    @Test func learnsOnlyBookmarks() {
        var library = Library()
        let verse = VerseRef("PSA", 23, 1)
        library.learn(verse, today: today)
        #expect(library.bookmarks == [verse: .joy])
        library.bookmark(verse, .love)
        #expect(library.bookmarks == [verse: .love] && library.learning.count == 1)
        library.stopLearning(verse)
        #expect(library.bookmarks == [verse: .love] && library.learning.isEmpty)
        library.learn(verse, today: today)
        #expect(library.bookmarks == [verse: .love])
        library.removeBookmark(verse)
        #expect(library.bookmarks.isEmpty && library.learning.isEmpty)
    }

    @Test func dropsBlankEntriesAndDoublePrayers() {
        var library = Library()
        library.save(Entry(title: "New entry", text: " \n", date: now))
        #expect(library.entries.isEmpty)
        library.pray(for: "Ruth")
        library.toggleAnswered(library.prayers[0])
        library.pray(for: " ruth ")
        library.pray(for: "")
        #expect(library.prayers.map(\.name) == ["Ruth"])
        #expect(library.prayers[0].answered == false)
    }

    @Test func versesComeBackLater() {
        var library = Library()
        let verse = VerseRef("PSA", 23, 1)
        library.learn(verse, today: today)
        #expect(library.dueVerse(on: today) == verse)
        library.practiced(verse, remembered: true, on: today, in: calendar)
        #expect(library.dueVerse(on: today) == nil)
        let tomorrow = today.adding(1, in: calendar)
        library.practiced(verse, remembered: true, on: tomorrow, in: calendar)
        #expect(library.learning[0].due == tomorrow.adding(3, in: calendar))
        library.practiced(verse, remembered: false, on: tomorrow, in: calendar)
        #expect(library.learning[0].due == tomorrow.adding(1, in: calendar))
    }

    @Test func remindersFollowTheCheckIns() {
        var library = Library()
        var night = library.checkIn(.night)
        night.reminds = false
        library.update(night)
        let reminders = Reminder.all(for: library.checkIns)
        #expect(reminders.map(\.hour) == [6, 12, 18])
        #expect(reminders[1].title == "Midday Pause" && reminders[1].body == "Come up for air.")
    }

    @Test func exportsText() {
        var library = Library()
        library.save(Entry(title: "On Psalm 23:2", text: "Still.", date: now, verse: VerseRef("PSA", 23, 2)))
        library.pray(for: "Dad")
        library.bookmark(VerseRef("JHN", 3, 16))
        let text = library.markdown { _ in "Today" }
        #expect(text.contains("## On Psalm 23:2\n\nToday\n\nStill.\n\n> He makes me lie down in green pastures; He leads me beside quiet waters.\n> Psalm 23:2"))
        #expect(text.contains("- Dad"))
        #expect(text.contains("## Bookmarks\n\n- John 3:16"))
    }

    @Test func hidesMoreAndMoreWords() {
        var words = HiddenWords("The LORD is my shepherd; I shall not want.")
        let hidden = { (words: HiddenWords) in words.words.indices.filter(words.hides).count }
        #expect(hidden(words) == 0)
        words.level = .hints
        #expect(hidden(words) == 2)
        words.show(3)
        #expect(hidden(words) == 1)
        words.level = .almost
        #expect(hidden(words) == 4)
        words.level = .recall
        #expect(hidden(words) == 9 && words.level.next == nil)
        #expect(HiddenWords("Jesus wept.", level: .hints).hides(1))
    }
}
