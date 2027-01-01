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

    /// A file as version 1 wrote it, with something in each of its parts.
    @Test mutating func losesNothingFromVersionOne() throws {
        let file = #"{"ambience":"stream","bibleTextSize":1,"checkIns":[{"minute":405,"minutes":{},"reminds":true,"speaks":false,"steps":["breathe","scripture","prayer"],"time":"morning"},{"minute":750,"minutes":{},"reminds":true,"speaks":false,"steps":["breathe","scripture","silence","gratitude"],"time":"midday"},{"minute":1080,"minutes":{},"reminds":true,"speaks":false,"steps":["breathe","scripture","journaling"],"time":"evening"},{"minute":1290,"minutes":{},"reminds":true,"speaks":false,"steps":["breathe","gratitude","silence"],"time":"night"}],"draft":{"date":"2026-12-23T04:26:40Z","id":"9B47B789-4904-4F91-B5CA-1D5EDB314F09","text":"Half a thought","title":""},"entries":[{"date":"2026-12-23T04:26:40Z","id":"A9E69B5D-AF88-405D-9FD6-C4FC05261904","mood":{"causes":[],"pleasantness":2,"words":[]},"text":"With Mum","title":"Tea"},{"date":"2026-12-23T04:11:40Z","id":"BAAEDF64-F2AC-49DD-95BE-79788A9ED261","text":"Rain","title":"Thankful for","verse":"PSA.23.1"}],"highlights":{"JHN.3.16":"love","PSA.23.1":"joy"},"learning":[{"due":"2026-12-23","level":0,"ref":"PSA.23.1"}],"name":"Sam","place":"PSA.23.1","prayers":[{"answered":false,"id":"34AB2168-9050-48C3-AE19-A947A8AEA502","name":"Ruth"},{"answered":true,"id":"6B421D70-D78E-499F-BBBC-B4E02E9555B1","name":"Dad"},{"answered":false,"id":"12028D68-40E6-43E6-B541-9036CDE85E22","name":"Our street"}],"prompt":3,"version":1,"visits":[{"day":"2026-11-14","time":"morning"},{"day":"2026-11-14","time":"midday"},{"day":"2026-11-14","time":"evening"}]}"#
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let disk = LibraryFile(folder: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(file.utf8).write(to: disk.url)
        library = try disk.load()
        library.tidyPrayers(on: today, in: calendar)
        try disk.save(library)

        // Newer versions may add keys, but each old value stays.
        func lost(_ old: Any, _ new: Any?, at path: String) -> [String] {
            if let old = old as? [String: Any] {
                let new = new as? [String: Any]
                return old.flatMap { lost($0.value, new?[$0.key], at: "\(path).\($0.key)") }
            }
            if let old = old as? [Any] {
                guard let new = new as? [Any], new.count == old.count else { return [path] }
                return zip(old, new).enumerated().flatMap { lost($1.0, $1.1, at: "\(path).\($0)") }
            }
            return (old as? NSObject) == (new as? NSObject) ? [] : [path]
        }
        var old = try #require(JSONSerialization.jsonObject(with: Data(file.utf8)) as? [String: Any])
        old["version"] = nil
        old["prayers"] = nil
        #expect(try lost(old, JSONSerialization.jsonObject(with: Data(contentsOf: disk.url)), at: "file") == [])
        #expect(try disk.load() == library)
        #expect(library.entries.map(\.kind) == [.journal, .gratitude])
        #expect(library.prayers.map(\.name) == ["Ruth", "Dad", "Our street"])
        #expect(library.prayers.map { $0.open != nil } == [true, false, true])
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
