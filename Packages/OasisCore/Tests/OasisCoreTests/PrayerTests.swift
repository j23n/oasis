import Foundation
import Testing
@testable import OasisCore

@Suite struct PrayerTests {
    var library = Library()

    private func later(_ days: Int) -> Day { today.adding(days, in: calendar) }
    private func open(_ name: String) -> Prayer? { library.prayers.first { $0.name == name }?.open }
    private func names(on day: Day = today) -> [String] {
        library.names(on: day, in: calendar).compactMap { library.person($0)?.name }
    }

    @discardableResult
    private mutating func add(_ name: String, _ ask: String = "", _ span: Prayer.Span = .aWhile, until: Day? = nil) throws -> UUID {
        // A macro can't change the library.
        let id = library.pray(for: name, ask: ask, span: span, until: until, on: today, in: calendar)
        return try #require(id)
    }

    @Test mutating func keepsOnePersonForEachName() throws {
        let ruth = try add("Ruth")
        let again = try add(" ruth ", "a calm mind"), blank = library.pray(for: " ", on: today, in: calendar)
        #expect(again == ruth && blank == nil)
        #expect(library.prayers.count == 1 && library.prayers[0].prayers.map(\.ask) == ["a calm mind"])
        library.rest(ruth, on: today)
        #expect(open("ruth") == nil)
        let renewed = try add("Ruth")
        #expect(renewed == ruth)
        #expect(library.prayers[0].prayers.map(\.isOpen) == [false, true])
    }

    @Test mutating func bringsUpThreeNamesAndThenTheOthers() throws {
        let all = ["A", "B", "C", "D", "E"]
        for name in all { try add(name, "", .always) }
        #expect(names() == ["A", "B", "C"])
        for (minute, id) in library.names(on: today, in: calendar).enumerated() {
            library.prayed(for: id, at: now.addingTimeInterval(Double(minute) * 60))
        }
        #expect(names() == ["D", "E", "A"])
    }

    @Test mutating func aNearDayComesFirstOnceADay() throws {
        for name in ["A", "B", "C"] { try add(name, "", .always) }
        try add("Far", "", .until, until: later(9))
        let ruth = try add("Ruth", "", .until, until: later(2))
        let marta = try add("Marta", "", .today)
        #expect(names() == ["Ruth", "Marta", "A"])
        library.prayed(for: ruth, at: now)
        library.prayed(for: marta, at: now)
        #expect(names() == ["A", "B", "C"])
        #expect(names(on: later(1)).first == "Ruth")
    }

    @Test mutating func aNameForTodayIsGoneTomorrow() throws {
        try add("Marta", "", .today)
        let dad = try add("Dad", "a good operation")
        library.answered(dad, note: "", at: now, on: today)
        try add("Dad", "", .today)
        library.tidyPrayers(on: today, in: calendar)
        #expect(library.prayers.count == 2)
        library.tidyPrayers(on: later(1), in: calendar)
        #expect(library.prayers.map(\.name) == ["Dad"])
        #expect(library.prayers[0].past.map(\.ask) == ["a good operation"])
    }

    @Test mutating func asksOnceAndThenLetsItRest() throws {
        let ruth = try add("Ruth", "a calm mind", .until, until: later(2))
        #expect(library.personToAskAbout(on: later(2)) == nil)
        #expect(names(on: later(3)).isEmpty)
        #expect(library.personToAskAbout(on: later(3)) == ruth)
        library.tidyPrayers(on: later(3), in: calendar)
        #expect(open("Ruth") != nil, "Nobody was asked yet.")
        library.askedAbout(ruth, on: later(3))
        #expect(library.personToAskAbout(on: later(3)) == nil)
        library.tidyPrayers(on: later(3), in: calendar)
        #expect(open("Ruth") != nil, "There is still time to answer today.")
        library.tidyPrayers(on: later(4), in: calendar)
        #expect(library.prayers[0].past.map(\.outcome) == [.rested])
        #expect(library.prayers[0].past.first?.ended == later(3))
    }

    @Test mutating func aWhileIsFourWeeksAndAlwaysHasNoEnd() throws {
        let street = try add("Our street")
        try add("Dad", "", .always)
        #expect(names(on: later(27)) == ["Our street", "Dad"])
        #expect(names(on: later(28)) == ["Dad"])
        #expect(library.personToAskAbout(on: later(900)) == street)
    }

    @Test mutating func goesOnWithTheSameOrSomethingNew() throws {
        let dad = try add("Dad", "a good operation", .until, until: today)
        library.askedAbout(dad, on: later(1))
        library.keepPraying(for: dad, name: "", ask: "a good operation", span: .aWhile, until: nil, on: later(1), in: calendar)
        #expect(library.prayers[0].prayers.count == 1 && open("Dad")?.asked == nil && open("Dad")?.until == later(28))
        library.keepPraying(for: dad, name: "Papa", ask: "patience", span: .always, until: nil, on: later(1), in: calendar)
        #expect(library.prayers[0].name == "Papa" && open("Papa")?.ask == "patience")
        #expect(library.prayers[0].past.map(\.ask) == ["a good operation"])
    }

    @Test mutating func keepsThanksInTheJournal() throws {
        let ruth = try add("Ruth", "a calm mind")
        let prayer = try #require(open("Ruth"))
        library.answered(ruth, note: " She got it! ", at: now, on: today)
        library.answered(ruth, note: "Twice", at: now, on: today)
        #expect(library.entries.map(\.id) == [prayer.id] && library.entries[0].text == "She got it!")
        #expect(library.entries[0].title == "Thankful for Ruth")
        #expect(library.prayers[0].past.first?.note == "She got it!")
        let dad = try add("Dad")
        library.answered(dad, note: "", at: now, on: today)
        #expect(library.entries.count == 1)
    }

    @Test mutating func opensNamesFromVersionOne() throws {
        let file = #"{"version":1,"prayers":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","name":"Ruth","answered":true},{"id":"7F9619FF-8B86-D011-B42D-00C04FC964FF","name":"Dad","answered":false}]}"#
        library = try Library.decode(Data(file.utf8))
        #expect(library == (try Library.decode(Data(file.utf8))))
        #expect(library.prayers[0].past.map(\.outcome) == [.answered])
        #expect(names() == ["Dad"])
        library.tidyPrayers(on: today, in: calendar)
        #expect(open("Dad")?.until == later(27))
        #expect(try Library.decode(library.encoded()) == library)
    }

    @Test func aRoundGoesThroughTheNames() {
        let (a, b) = (UUID(), UUID())
        var round = PrayerRound(names: [a, b])
        #expect(round.page == .name(a) && round.place == 0)
        round.somethingChanged()
        #expect(round.page == .change(a))
        round.next()
        #expect(round.page == .name(a), "Not now goes back to the name.")
        round.somethingChanged()
        round.giveThanks()
        #expect(round.page == .thanks(a))
        round.leave()
        #expect(round.page == .name(b) && round.names == [b])
        round.next()
        #expect(round.page == .anyoneElse && round.place == nil)
        round.next()
        #expect(round.page == .anyoneElse)
        let new = UUID()
        round.add(new)
        #expect(round.page == .name(new))
        #expect(PrayerRound(names: []).page == .anyoneElse)
    }

    @Test func aRoundAsksFirst() {
        let (a, due) = (UUID(), UUID())
        var round = PrayerRound(names: [a], asksAbout: due)
        #expect(round.page == .change(due))
        var other = round
        round.keepPraying()
        #expect(round.page == .name(due) && round.names == [due, a])
        other.next()
        #expect(other.page == .name(a))
    }
}
