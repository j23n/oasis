import Foundation
import Testing
@testable import OasisCore

/// The prayers on the iPhone and the watch, which hear from each other late and in any order.
@Suite struct PrayerChangeTests {
    var phone = Library(), watch = Library()

    init() {
        phone.pray(for: "Ruth", ask: "a calm mind", on: today, in: calendar)
        sync()
    }

    private var ruth: PrayerFor.ID { phone.prayers[0].id }
    private func later(_ days: Int) -> Day { today.adding(days, in: calendar) }

    private mutating func sync(waiting: [Handover] = []) {
        watch.followPrayers(WatchSnapshot(phone, savesMinutes: false, savesMoods: false, received: []), waiting: waiting)
    }

    /// Does something on the watch, and gives what the iPhone gets.
    private mutating func onWatch(_ change: PrayerChange?) throws -> Handover {
        let change = try #require(change)
        watch.take(change, at: now)
        let handover = Handover(date: now, prayer: change)
        return try JSONDecoder().decode(Handover.self, from: JSONEncoder().encode(handover))
    }

    @Test mutating func theWatchOnlyGetsOpenPrayers() {
        phone.rest(ruth, on: today)
        phone.pray(for: "Ruth", ask: String(repeating: "a", count: 500), on: today, in: calendar)
        phone.pray(for: "Hannah", on: today, in: calendar)
        phone.answered(phone.prayers[1].id, note: "She is home", at: now, on: today)
        for number in 0..<80 { phone.pray(for: "Name \(number)", on: today, in: calendar) }
        sync()
        #expect(watch.prayers.count == Library.peopleOnTheWatch)
        #expect(watch.prayers.allSatisfy { $0.prayers.count == 1 && $0.open != nil })
        #expect(watch.person(ruth)?.open?.ask.count == Library.lettersOnTheWatch)
        #expect(watch.entries.isEmpty)
    }

    @Test mutating func theSharedLibraryNeverGetsTheNames() {
        var shared = Library()
        let change = Handover(date: now, prayer: watch.adding("Marta", span: .always, on: today, in: calendar))
        shared.follow(WatchSnapshot(phone, savesMinutes: false, savesMoods: false, received: []), waiting: [change])
        #expect(shared.prayers.isEmpty)
    }

    @Test mutating func aNameFromTheWatchReachesTheIPhone() throws {
        let added = try onWatch(watch.adding(" Marta ", span: .today, on: today, in: calendar))
        // News from before the iPhone had it don't take it away.
        sync(waiting: [added])
        #expect(watch.prayers.map(\.name) == ["Ruth", "Marta"])
        phone.take(added)
        phone.take(added)
        #expect(phone.prayers.map(\.name) == ["Ruth", "Marta"])
        #expect(phone.prayers[1].id == watch.prayers[1].id && phone.prayers[1].open == watch.prayers[1].open)
        #expect(phone.prayers[1].open?.until == today)
        #expect(watch.adding("  ", span: .always, on: today, in: calendar) == nil)
    }

    @Test mutating func aNameThatTheIPhoneKnowsStaysOnePerson() throws {
        // The watch doesn't know who is at rest.
        phone.rest(ruth, on: today)
        sync()
        #expect(watch.prayers.isEmpty)
        let added = try onWatch(watch.adding("ruth", span: .always, on: today, in: calendar))
        var busy = phone
        phone.take(added)
        #expect(phone.prayers.count == 1 && phone.prayers[0].name == "Ruth" && phone.prayers[0].prayers.count == 2)
        // A later change finds the prayer, although the person has another id here.
        phone.take(try onWatch(watch.change(watch.prayers[0].id, .answered, on: today)))
        #expect(phone.prayers[0].past.first?.outcome == .answered)

        busy.pray(for: "Ruth", ask: "sleep", span: .today, on: today, in: calendar)
        busy.take(added)
        #expect(busy.prayers.count == 1 && busy.prayers[0].open?.ask == "sleep" && busy.prayers[0].open?.span == .always)
    }

    @Test mutating func sayingAKnownNameOnTheWatchGoesOn() throws {
        phone.take(try onWatch(watch.adding("Ruth", span: .always, on: today, in: calendar)))
        #expect(phone.prayers.count == 1 && phone.prayers[0].prayers.count == 1)
        #expect(phone.prayers[0].open?.ask == "a calm mind" && phone.prayers[0].open?.until == nil)
    }

    @Test mutating func lateNewsCannotEndANewerPrayer() throws {
        let rested = try onWatch(watch.change(ruth, .rested, on: today))
        sync()
        let answered = try onWatch(watch.change(ruth, .answered, on: today))
        phone.rest(ruth, on: today)
        phone.pray(for: "Ruth", ask: "sleep", on: today, in: calendar)
        phone.take(answered)
        phone.take(rested)
        #expect(phone.prayers[0].open?.ask == "sleep")
        // An answer says more than rest.
        #expect(phone.prayers[0].past.map(\.outcome) == [.answered])
    }

    @Test mutating func goesOnInAnyOrder() throws {
        let over = later(30), start = (phone, watch)
        let asked = try onWatch(watch.change(ruth, .asked, on: over))
        #expect(watch.personToAskAbout(on: over) == nil)
        let kept = try onWatch(watch.keeping(ruth, on: over, in: calendar))
        #expect(watch.person(ruth)?.open?.until == later(57))
        for order in [[asked, kept], [kept, asked], [asked, kept, asked]] {
            phone = start.0
            for handover in order { phone.take(handover) }
            #expect(phone.person(ruth)?.open == watch.person(ruth)?.open)
        }
        // The iPhone heard only the question, and the prayer came to rest before the answer arrived.
        phone = start.0
        phone.take(asked)
        phone.tidyPrayers(on: later(31), in: calendar)
        #expect(phone.person(ruth)?.open == nil)
        phone.take(kept)
        #expect(phone.person(ruth)?.open?.until == later(57))
    }

    @Test mutating func keepsADayThatIsStillToCome() throws {
        phone.pray(for: "Ruth", ask: "a calm mind", span: .until, until: later(2), on: today, in: calendar)
        sync()
        #expect(watch.keeping(ruth, on: today, in: calendar)?.what == .lasts(span: .until, until: later(2)))
        #expect(watch.keeping(ruth, on: later(3), in: calendar)?.what == .lasts(span: .aWhile, until: later(30)))
    }

    @Test mutating func theLatestTimeThatANameCameUpCounts() throws {
        let change = try #require(watch.change(ruth, .cameUp, on: today))
        phone.prayed(for: ruth, at: now)
        phone.take(Handover(date: now.addingTimeInterval(-60), prayer: change))
        #expect(phone.person(ruth)?.open?.prayed == now)
        phone.take(Handover(date: now.addingTimeInterval(60), prayer: change))
        #expect(phone.person(ruth)?.open?.prayed == now.addingTimeInterval(60))
    }

    @Test mutating func thanksThatWereSpokenAreKeptOnce() throws {
        let prayer = try #require(watch.person(ruth)?.open), change = watch.change(ruth, .answered, on: today)
        let entry = Entry(
            id: prayer.id, kind: .gratitude, title: "Thankful for Ruth", text: "", date: now,
            recording: Recording(file: "a.m4a", seconds: 4))
        let handover = Handover(date: now, entry: entry, prayer: change)
        phone.take(handover)
        phone.take(handover)
        #expect(phone.entries == [entry])
        #expect(phone.person(ruth)?.past.first?.outcome == .answered)
    }
}
