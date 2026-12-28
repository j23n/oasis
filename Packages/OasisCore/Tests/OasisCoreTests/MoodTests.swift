import Foundation
import Testing

@testable import OasisCore

private let start = Date(timeIntervalSince1970: 1_800_000_000)

@Suite struct MoodTests {
    @Test func turnsIntoAppleHealthsNumberAndBack() {
        #expect(Mood(3).valence == 1 && Mood(-9).valence == -1 && Mood(0).valence == 0)
        #expect(Mood.range.allSatisfy { Mood(valence: Mood($0).valence).pleasantness == $0 })
        #expect(Mood(1).title == "Slightly pleasant")
        #expect(Mood(1, words: [.grateful, .calm]).title == "Grateful")
    }

    @Test func offersWordsForEveryMood() {
        #expect(Mood.range.allSatisfy { !Feeling.fitting($0).isEmpty })
        #expect(Set(Mood.range.flatMap(Feeling.fitting)) == Set(Feeling.allCases))
    }

    @Test func skipsWordsOfANewerVersion() throws {
        let data = Data(#"{"pleasantness": 2, "words": ["happy", "zesty"], "causes": ["family"]}"#.utf8)
        #expect(try JSONDecoder().decode(Mood.self, from: data) == Mood(2, words: [.happy], causes: [.family]))
    }

    @Test func staysWithAnEntryAndADraft() throws {
        var library = Library()
        let fact = try #require(DayFact.daylight(minutes: 52))
        library.save(Entry(title: "After Examen", text: "", date: start, mood: Mood(1)))
        library.draft = Entry(title: fact.question, text: "Low and gold.", date: start, fact: fact)
        library.name = "Anna"
        #expect(library.entries.count == 1)
        #expect(try Library.decode(library.encoded()) == library)
        let isKept = library.finishDraft(at: start + 60)
        #expect(isKept)
        #expect(library.draft == nil && library.entries.map(\.title) == [fact.question, "After Examen"])
        #expect(library.entries[0].fact == fact && library.entries[0].date == start + 60)
        library.draft = Entry(title: "What made you glad today?", text: " ", date: start)
        let isBlankKept = library.finishDraft(at: start)
        #expect(!isBlankKept && library.entries.count == 2)
    }
}

@Suite struct DayFactTests {
    @Test func leavesOutWhatIsTooSmall() {
        #expect(DayFact.movement("walk", minutes: 4, at: "5:10 PM") == nil)
        #expect(DayFact.daylight(minutes: 9) == nil)
        #expect(DayFact.sleep(minutes: 40) == nil)
        #expect(DayFact.mindful(minutes: 0) == nil)
    }

    @Test func saysWhatHappened() {
        #expect(DayFact.movement("walk", minutes: 38, at: "5:10 PM")?.title == "38 minute walk")
        #expect(DayFact.sleep(minutes: 430)?.title == "7 h 10 min")
        #expect(DayFact.sleep(minutes: 430)?.question == "You slept for about 7 hours. How did you wake up?")
        #expect(DayFact.daylight(minutes: 120)?.title == "2 h outside")
        #expect(DayFact.mood(Mood(-2), at: "1:20 PM").title == "Unpleasant")
    }

    @Test func countsOverlappingTimeOnce() {
        let stretch = { (from: Double, to: Double) in DateInterval(start: start + from * 60, end: start + to * 60) }
        #expect(DayFact.minutes(of: [stretch(50, 90), stretch(0, 60), stretch(10, 20), stretch(120, 125)]) == 95)
        #expect(DayFact.minutes(of: []) == 0)
    }
}
