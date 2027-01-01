import Foundation
import Testing
@testable import OasisCore

@Suite struct WatchTests {
    @Test func leavesReadingToTheIPhone() {
        #expect(CheckIn.starting(.midday).onWatch.steps == [.breathe, .silence, .gratitude])
        #expect(CheckIn(time: .morning, minute: 0, steps: [.scripture, .learn]).onWatch.steps == [.breathe])
        var checkIn = CheckIn.starting(.midday)
        checkIn.change(.silence, longer: true)
        #expect(checkIn.onWatch.total == 6)
    }

    @Test func aPauseOnBothCountsOnce() {
        var library = Library()
        library.finish(.midday, on: today)
        let handover = Handover(date: now, visit: Visit(day: today, time: .midday))
        library.take(handover)
        library.take(handover)
        #expect(library.visits(to: .midday) == 1)
    }

    @Test func putsAnEntryTogetherInAnyOrder() {
        let id = UUID(), recording = Recording(file: "a.m4a", seconds: 9)
        let sound = Handover(date: now, entry: Entry(id: id, title: Content.prompt(0), text: "", date: now, recording: recording))
        let mood = Handover(date: now, entry: Entry(id: id, title: Content.prompt(0), text: "", date: now, mood: Mood(2)))
        for order in [[sound, mood], [mood, sound], [sound, mood, sound]] {
            var library = Library()
            for handover in order { library.take(handover) }
            #expect(library.entries.count == 1)
            #expect(library.entries.first?.recording == recording)
            #expect(library.entries.first?.mood == Mood(2))
            #expect(library.prompt == 1)
        }
    }

    @Test func theWatchFollowsTheIPhone() throws {
        var phone = Library(), watch = Library()
        for back in 0..<80 { phone.finish(.midday, on: today.adding(-back, in: calendar)) }
        var checkIn = phone.checkIn(.night)
        checkIn.shift(by: 30)
        phone.update(checkIn)
        phone.prompt = 4
        let snapshot = WatchSnapshot(phone, savesMinutes: true, savesMoods: false, received: [])
        let sent = try JSONDecoder().decode(WatchSnapshot.self, from: JSONEncoder().encode(snapshot))
        #expect(sent == snapshot)

        watch.finish(.evening, on: today)
        let waiting = Handover(date: now, visit: Visit(day: today, time: .evening))
        watch.follow(sent, waiting: [waiting])
        #expect(watch.visits(to: .midday) == Growth.full)
        #expect(watch.isDone(.midday, on: today))
        #expect(watch.isDone(.evening, on: today))
        #expect(watch.checkIn(.night).minute == 22 * 60)
        #expect(watch.prompt == 4)
        watch.follow(sent, waiting: [])
        #expect(!watch.isDone(.evening, on: today))
    }

    @Test func keepsHandoversUntilTheyAreRemoved() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let sound = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).m4a")
        defer { try? FileManager.default.removeItem(at: url) }
        let folder = HandoverFolder(url: url)
        #expect(folder.all().isEmpty)
        try Data("sound".utf8).write(to: sound)
        let late = Handover(date: now.addingTimeInterval(60), visit: Visit(day: today, time: .night))
        let early = Handover(date: now, entry: Entry(title: "Tea", text: "", date: now, recording: Recording(file: "a.m4a", seconds: 2)))
        try folder.add(late)
        try folder.add(early, sound: sound)
        try folder.add(late)
        #expect(folder.all() == [early, late])
        #expect(folder.sound(of: early) != nil)
        #expect(folder.sound(of: late) == nil)
        folder.remove(early.id)
        #expect(folder.all() == [late])
        #expect(folder.sound(of: early) == nil)
    }

    @Test func aGlanceFollowsTheDay() {
        func at(_ hour: Int, _ minute: Int) -> Date {
            calendar.date(bySettingHour: hour, minute: minute, second: 0, of: today.date(in: calendar)) ?? now
        }
        var library = Library()
        #expect(library.glance(at: at(10, 0), in: calendar).time == .morning)
        #expect(library.glance(at: at(10, 0), in: calendar).isNow)
        library.finish(.morning, on: today)
        let next = library.glance(at: at(10, 0), in: calendar)
        #expect(next.time == .midday && !next.isNow && !next.isDone)
        #expect(next.length == 5)
        #expect(library.glance(at: at(12, 30), in: calendar).isNow)
        for time in TimeOfDay.allCases { library.finish(time, on: today) }
        #expect(library.glance(at: at(23, 0), in: calendar).isDone)

        let glances = library.glances(from: at(10, 0), in: calendar)
        #expect(glances.count == 10)
        #expect(glances.map(\.date) == glances.map(\.date).sorted())
        #expect(glances.last?.date ?? now <= at(10, 0).addingTimeInterval(24 * 3600))
        // Tomorrow begins anew.
        #expect(glances.contains { $0.time == .morning && !$0.isDone })
    }
}
