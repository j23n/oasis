#if DEBUG
import Foundation
import OasisCore

/// Made-up data for `-demo YES`, and `-show <screen>` for the pictures. Nothing of it is saved.
enum Demo {
    static func start() -> AppModel? {
        let arguments = UserDefaults.standard
        guard arguments.bool(forKey: "demo") else { return nil }
        let show = arguments.string(forKey: "show") ?? "midday"
        let hour = switch show {
        case "first-day", "morning", "gratitude", "journaling": 7
        case "evening", "prayer": 18
        case "night", "guided": 21
        default: 12
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let day = calendar.date(from: DateComponents(year: 2026, month: 5, day: 14, hour: hour, minute: 40)) ?? .now
        let launched = Date.now
        let clock = { day.addingTimeInterval(Date.now.timeIntervalSince(launched)) }
        let store = OasisStore(library: library(show, today: day, calendar: calendar), calendar: calendar, clock: clock)
        let settings = UserDefaults(suiteName: "demo") ?? .standard
        settings.removePersistentDomain(forName: "demo")
        if show != "finished-offer" { settings.set(true, forKey: "offered.reminders") }
        let app = AppModel(
            store: store, reminders: Reminders(isDemo: true), health: HealthLog(settings: settings, isDemo: true),
            settings: settings, sound: SoundPlayer(isSilent: true))
        open(show, in: app)
        return app
    }

    private static func library(_ show: String, today: Date, calendar: Calendar) -> Library {
        var library = Library()
        guard show != "first-day", show != "journal-empty" else { return library }
        let day = Day(today, in: calendar)
        for (time, count) in [(TimeOfDay.morning, 34), (.midday, 48), (.evening, 30), (.night, 41)] {
            for back in 1...count { library.finish(time, on: day.adding(-back, in: calendar)) }
            if time.index < library.current(at: calendar.component(.hour, from: today) * 60 + 40, on: day).index {
                library.finish(time, on: day)
            }
        }
        for (title, text, back) in [
            ("What do you want to carry into tomorrow?", "Less than I packed. The people, mostly.", 2),
            ("For Ruth’s interview", "She got it! Prayed about this for weeks.", 1),
            ("Everyone at one table", "Loud, late, and I would not change a thing. We ran out of chairs, so the children ate on the stairs and told us stories from up there.", 0),
        ] {
            let date = day.adding(-back - 1, in: calendar).date(in: calendar)
            library.save(OasisCore.Entry(title: title, text: text, date: date))
        }
        for name in ["Ruth", "Dad", "Our street"] { library.pray(for: name) }
        if let ruth = library.prayers.first { library.toggleAnswered(ruth) }
        library.mark(VerseRef("PSA", 23, 3), .peace)
        library.mark(VerseRef("PSA", 23, 6), .joy)
        library.toggleSaved(VerseRef("ROM", 8, 38))
        library.learn(VerseRef("PSA", 23, 1), today: day)
        return library
    }

    private static func open(_ show: String, in app: AppModel) {
        switch show {
        case "edit": app.sheet = .edit(.midday)
        case "breathe": app.practice(.breathe)
        case "check-in": app.begin(.midday)
        case "scripture": app.practice(.scripture)
        case "silence": app.practice(.silence)
        case "gratitude": app.practice(.gratitude)
        case "journaling": app.practice(.journaling)
        case "prayer": app.practice(.prayer)
        case "learn": app.practice(.learn)
        case "guided": app.practice(.guided)
        case "finished", "finished-offer":
            app.begin(.midday)
            app.endRun(isDone: true)
        case "practices": app.tab = .practices
        case "bible": app.tab = .bible
        case "bible-long": app.open(VerseRef("ROM", 8, 28))
        case "books": (app.tab, app.sheet) = (.bible, .books)
        case "search": (app.tab, app.sheet) = (.bible, .search)
        case "kept": (app.tab, app.sheet) = (.bible, .kept)
        case "journal", "journal-empty": app.tab = .journal
        case "entry":
            app.tab = .journal
            app.sheet = app.store.library.entries.first.map { .entry($0) }
        case "settings": (app.tab, app.sheet) = (.practices, .settings)
        default: break
        }
    }

    /// What the search starts with in the pictures.
    static var query: String {
        UserDefaults.standard.string(forKey: "show") == "search" ? "quiet waters" : ""
    }
}
#endif
