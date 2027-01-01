import Foundation
import OasisCore

/// Made-up data for `-demo YES`, and `-show <screen>` for the pictures. Nothing of it is saved.
enum WatchDemo {
    static var show: String { UserDefaults.standard.string(forKey: "show") ?? "" }

    #if DEBUG
    static func start() -> WatchModel? {
        guard UserDefaults.standard.bool(forKey: "demo") else { return nil }
        let show = show
        let hour = switch show {
        case "morning", "first-day", "prayer", "prayer-end", "prayer-change", "prayer-thanks", "prayer-add": 7
        case "evening", "journal": 18
        case "night", "guided", "verse-night": 21
        case "after-midnight", "finished-night": 0
        default: 12
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        // January 30 has the longest verse of the year.
        let (month, date) = show == "verse-long" ? (1, 30) : (5, 14)
        let day = calendar.date(from: DateComponents(year: 2026, month: month, day: date, hour: hour, minute: 40)) ?? .now
        let launched = Date.now
        let clock = { day.addingTimeInterval(Date.now.timeIntervalSince(launched)) }
        var library = Library()
        if show != "first-day" {
            let today = library.day(at: day, in: calendar)
            for (time, count) in [(TimeOfDay.morning, 34), (.midday, 41), (.evening, 22), (.night, 48)] {
                for back in 1...count { library.finish(time, on: today.adding(-back, in: calendar)) }
            }
            if hour != 7 { library.finish(.morning, on: today) }
            if show == "done" { library.finish(.midday, on: today) }
        }
        let store = OasisStore(library: library, calendar: calendar, clock: clock)
        var names = Library()
        let now = names.day(at: day, in: calendar)
        names.pray(for: "Ruth", ask: "a calm mind at Friday’s interview", on: now, in: calendar)
        names.pray(for: "Dad", ask: "patience with his new knee", on: now, in: calendar)
        names.pray(for: "Our street", on: now, in: calendar)
        let people = OasisStore(library: names, calendar: calendar, clock: clock)
        let settings = UserDefaults(suiteName: "demo") ?? .standard
        settings.removePersistentDomain(forName: "demo")
        let phone = PhoneLink(store: store, people: people, settings: settings, folder: nil)
        if show == "day" {
            phone.handOver(entry: Entry(title: "", text: "", date: day, recording: Recording(file: "demo.m4a", seconds: 20)))
        }
        if show != "offer" { settings.set(true, forKey: "offered.reminders") }
        let app = WatchModel(
            store: store, people: people, phone: phone, reminders: Reminders(isDemo: true), health: WatchHealth(isDemo: true),
            settings: settings, isDemo: true)
        open(show, in: app)
        return app
    }

    private static func open(_ show: String, in app: WatchModel) {
        switch show {
        case "breathe": app.begin(.midday)
        case "silence": app.practice(.silence)
        case "silence-on":
            app.practice(.silence)
            app.run?.toggleClock()
        case "guided":
            app.practice(.guided)
            app.run?.toggleClock()
        case "gratitude":
            app.begin(.midday)
            while let run = app.run, run.step != .gratitude, run.advance() {}
        case "journal", "journal-on": app.practice(.journaling)
        case "prayer": app.practice(.prayer)
        case "prayer-change", "prayer-thanks":
            app.practice(.prayer)
            app.run?.prayers.somethingChanged()
            if show == "prayer-thanks" { app.run?.prayers.giveThanks() }
        case "prayer-end", "prayer-add":
            app.practice(.prayer)
            guard let prayers = app.run?.prayers else { return }
            Task {
                while prayers.round.place != nil { await prayers.finishName(isStill: true) }
                if show == "prayer-add" { prayers.newName = "Marta" }
            }
        case "finished", "mood", "offer", "finished-night":
            app.begin(show == "finished-night" ? .night : .midday)
            app.endRun(isDone: true)
        default: break
        }
        if show == "journal-on", let run = app.run { Task { await run.recorder.start() } }
    }
    #endif
}
