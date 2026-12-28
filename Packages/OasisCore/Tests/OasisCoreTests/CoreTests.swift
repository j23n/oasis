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

    @Test func timedStepsMoveOnAndTheOthersWait() {
        let checkIn = CheckIn(time: .night, minute: 0, steps: [.breathe, .silence, .gratitude])
        var session = Session(checkIn: checkIn, now: now)
        #expect(!session.isReadyToMoveOn(at: now + 59))
        #expect(session.isReadyToMoveOn(at: now + 60))
        session.advance(at: now + 60, flowing: true)
        #expect(session.step == .silence && session.clock.isRunning)
        session.clock.pause(at: now + 70)
        #expect(!session.isReadyToMoveOn(at: now + 9000))
        session.advance(at: now + 9000, flowing: true)
        #expect(!session.isReadyToMoveOn(at: now + 99_000))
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
    func top(_ layers: [TreeLayer]) -> Double {
        layers.flatMap(\.segments).map { segment in
            switch segment {
            case .move(let p), .line(let p), .quad(let p, _), .curve(let p, _, _): -p.y
            case .close: 0
            }
        }.max() ?? 0
    }

    @Test(arguments: Tree.allCases) func everyVisitMakesItTaller(_ tree: Tree) {
        let heights = (0...Growth.full).map { top(tree.layers(visits: $0)) }
        #expect(zip(heights, heights.dropFirst()).allSatisfy { $0 < $1 })
        #expect(top(tree.layers(visits: 500)) == heights.last)
        #expect(heights[0] > 20 && heights[Growth.full] < 330)
    }

    @Test func thePalmIsTheTallest() {
        #expect(Tree.allCases.max { top($0.layers(visits: 60)) < top($1.layers(visits: 60)) } == .palm)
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
        #expect(library.next(on: today)?.time == .morning)
        library.finish(.night, on: today)
        #expect(library.current(at: 23 * 60, on: today) == .night)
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
        library.mark(VerseRef("PSA", 23, 3), .peace)
        library.toggleSaved(VerseRef("JHN", 3, 16))
        library.learn(VerseRef("PSA", 23, 1), today: today)
        library.ambience = .rain
        #expect(try Library.decode(library.encoded()) == library)
    }

    @Test func refusesAFileFromANewerApp() throws {
        #expect(throws: Library.TooNew(version: 9)) { try Library.decode(Data(#"{"version":9}"#.utf8)) }
        #expect(try Library.decode(Data(#"{"version":1,"highlights":{"PSA.1.1":"glitter","PSA.1.2":"joy"}}"#.utf8)).highlights.count == 1)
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
        #expect(reminders[1].body == "Breathwork, scripture, silence, gratitude. 7 minutes, whenever you're ready.")
    }

    @Test func exportsText() {
        var library = Library()
        library.save(Entry(title: "On Psalm 23:2", text: "Still.", date: now, verse: VerseRef("PSA", 23, 2)))
        library.pray(for: "Dad")
        let text = library.markdown { _ in "Today" }
        #expect(text.contains("## On Psalm 23:2\n\nToday\n\nStill.\n\n> He makes me lie down in green pastures; He leads me beside quiet waters.\n> Psalm 23:2"))
        #expect(text.contains("- Dad"))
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
