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
        case "first-day", "morning", "gratitude", "prayer", "prayer-end", "prayer-change", "prayer-thanks": 7
        case "evening", "journaling", "journaling-day": 18
        case "night", "guided", "finished-night": 21
        case "after-midnight": 0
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
        if show != "finished-offer" { for item in HealthLog.Saving.allCases { settings.set(true, forKey: item.rawValue) } }
        if show != "journal-ask" {
            settings.set(["movement", "daylight", "sleep", "mood"], forKey: "readsFromHealth")
        }
        if !show.hasPrefix("welcome") { settings.set(true, forKey: "welcomed") }
        let app = AppModel(
            store: store, reminders: Reminders(isDemo: true), health: HealthLog(settings: settings, isDemo: true, demo: facts),
            settings: settings, sound: SoundPlayer(isSilent: true),
            wordsOf: { _ in
                try await Task.sleep(for: .seconds(1))
                return spoken
            })
        open(show, in: app)
        return app
    }

    private static let facts: [DayFact] = [
        .movement("walk", minutes: 38, at: "11:10 AM"), .daylight(minutes: 52), .sleep(minutes: 430),
        .mood(Mood(2), at: "9:20 AM"),
    ].compactMap(\.self)

    private static let spoken = "Ruth called on her way home, just to tell me about her day. I had forgotten how good that is."

    private static func library(_ show: String, today: Date, calendar: Calendar) -> Library {
        var library = Library()
        guard show != "first-day", !show.hasPrefix("welcome") else { return library }
        library.name = "Anna"
        let day = library.day(at: today, in: calendar)
        if show == "breathe-silence" { library.update(CheckIn(time: .midday, minute: 750, steps: [.breathe, .silence], minutes: [.silence: 1])) }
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
            library.save(OasisCore.Entry(
                title: title, text: text, date: date, mood: back == 2 ? nil : Mood(2, words: [back == 0 ? .joyful : .grateful]),
                fact: back == 2 ? .sleep(minutes: 440) : nil))
        }
        library.save(OasisCore.Entry(
            kind: .gratitude, title: OasisCore.Entry.thanks, text: spoken, date: day.adding(-1, in: calendar).date(in: calendar),
            recording: Recording(file: "ruth.m4a", seconds: 24, isWrittenOut: true)))
        if show == "recorded" {
            library.draft = OasisCore.Entry(
                kind: .gratitude, title: OasisCore.Entry.thanks, text: spoken, date: today,
                recording: Recording(file: "draft.m4a", seconds: 24, isWrittenOut: true))
        }
        if show == "journal-walk", let walk = facts.first {
            library.draft = OasisCore.Entry(
                title: walk.question, text: "The river path was empty and the light was low and gold. I said the verse out loud at the bridge, and laughed at myself.",
                date: today, mood: Mood(2, words: [.grateful]), fact: walk)
        }
        if show.hasPrefix("plan") || show == "source" || show == "bible-plan", let mark = Plan(book: "MRK") {
            var midday = library.checkIn(.midday)
            midday.change(.scripture, longer: true)
            midday.followsPlan = true
            library.update(midday)
            library.choose(mark)
            library.read(Passage("MRK", 3, 20, through: 35), on: day.adding(show == "plan-return" ? -14 : -1, in: calendar))
            if show == "plan-last" || show == "plan-finished" { library.goOn(from: VerseRef("MRK", 16, 14)) }
            if show == "plan-finished" { library.read(Passage("MRK", 16, 14, through: 20), on: day) }
            if show == "plan-mixed" { library.choose(.mixed) }
            if show == "plan-psalm" { library.choose(.bible); library.goOn(from: VerseRef("PSA", 42, 1)) }
        }
        pray(show, in: &library, on: day, calendar: calendar)
        library.bookmark(VerseRef("PSA", 23, 3), .peace)
        library.bookmark(VerseRef("PSA", 23, 6))
        library.bookmark(VerseRef("ROM", 8, 38), .love)
        library.learn(VerseRef("PSA", 46, 10), today: day)
        library.practiced(VerseRef("PSA", 23, 1), remembered: true, on: day.adding(-1, in: calendar), in: calendar)
        library.practiced(VerseRef("PSA", 23, 1), remembered: true, on: day, in: calendar)
        return library
    }

    private static func pray(_ show: String, in library: inout Library, on day: Day, calendar: Calendar) {
        func back(_ days: Int) -> Day { day.adding(-days, in: calendar) }
        func add(_ name: String, _ ask: String, _ span: Prayer.Span, until: Day? = nil, from: Day) -> PrayerFor.ID? {
            library.pray(for: name, ask: ask, span: span, until: until, on: from, in: calendar)
        }
        if let hannah = add("Hannah", "a safe birth", .aWhile, from: back(70)) {
            library.answered(hannah, note: "", at: back(60).date(in: calendar), on: back(60))
        }
        if let tim = add("Tim", "a friend in the new town", .aWhile, from: back(40)) { library.rest(tim, on: back(12)) }
        if let dad = add("Dad", "a clear word from the doctors", .aWhile, from: back(130)) {
            library.rest(dad, on: back(110))
            _ = add("Dad", "a good operation", .aWhile, from: back(40))
            // Without an entry of its own in the journal.
            library.answered(dad, note: "", at: back(30).date(in: calendar), on: back(30))
        }
        let isOver = show == "prayer-change" || show == "prayer-thanks"
        _ = add("Ruth", "a calm mind at Friday’s interview", .until, until: isOver ? back(6) : back(-1), from: back(9))
        _ = add("Dad", "patience with his new knee", .always, from: back(20))
        _ = add("Our street", "", .aWhile, from: back(3))
        _ = add("Marta", "", .aWhile, from: day)
    }

    private static func open(_ show: String, in app: AppModel) {
        switch show {
        case "edit": app.sheet = .edit(.midday)
        case "breathe": app.practice(.breathe)
        case "check-in": app.begin(.midday)
        case "scripture": app.practice(.scripture)
        case "silence": app.practice(.silence)
        case "gratitude": app.practice(.gratitude)
        case "journaling", "journaling-day": app.practice(.journaling)
        case "prayer", "prayer-change": app.practice(.prayer)
        case "prayer-end":
            app.practice(.prayer)
            Task { while app.run?.person != nil { await app.run?.finishName(isStill: true) } }
        case "prayer-thanks":
            app.practice(.prayer)
            app.run?.giveThanks()
        case "prayer-add": (app.tab, app.journalSide, app.sheet) = (.journal, .people, .prayer(.new))
        case "people": (app.tab, app.journalSide) = (.journal, .people)
        case "person":
            (app.tab, app.journalSide) = (.journal, .people)
            app.sheet = app.store.library.prayers.first { $0.name == "Dad" }.map { .person($0.id) }
        case "learn": app.practice(.learn)
        case "guided": app.practice(.guided)
        case "finished", "finished-offer", "finished-night":
            app.begin(show == "finished-night" ? .night : .midday)
            app.endRun(isDone: true)
        case "mood", "mood-words", "mood-causes": (app.tab, app.sheet) = (.journal, .mood(.draft))
        case "memorize": app.tab = .memorize
        case "bible": app.tab = .bible
        case "bible-long": app.open(VerseRef("ROM", 8, 28))
        case "books": (app.tab, app.sheet) = (.bible, .books)
        case "search": (app.tab, app.sheet) = (.bible, .search)
        case "bookmarks": (app.tab, app.sheet) = (.bible, .bookmarks)
        case "verse": app.tab = .bible
        case "journal", "journal-day", "journal-ask", "journal-walk": app.tab = .journal
        case "journal-thanks", "recorded":
            app.tab = .journal
            if show == "journal-thanks" { app.toggleGratitude() }
        case "recording":
            app.tab = .journal
            app.record { app.draft.recording = $0 }
        case "entries", "entries-thanks":
            app.tab = .journal
            app.isOnWhite = false
        case "entry-voice":
            app.tab = .journal
            app.sheet = app.store.library.entries.first { $0.recording != nil }.map { .entry($0) }
        case "entry":
            app.tab = .journal
            app.sheet = app.store.library.entries.first.map { .entry($0) }
        case "settings": app.sheet = .settings
        case "plan-page", "plan-mixed", "plan-finished": app.sheet = .plan
        case "plan-choose": app.sheet = .choosePlan
        case "plan-read", "plan-return", "plan-last", "plan-psalm": app.readPlan()
        case "plan-done":
            app.begin(.midday)
            while app.run?.advance() == true {}
            app.endRun(isDone: true)
        case "source": app.sheet = .edit(.midday)
        case "bible-plan": app.tab = .bible
        case "chapters": (app.tab, app.sheet) = (.bible, .books)
        case "health": app.sheet = .health
        default: break
        }
    }

    private static var show: String { UserDefaults.standard.string(forKey: "show") ?? "" }

    /// What the search starts with in the pictures.
    static var query: String { show == "search" ? "quiet waters" : "" }
    /// The verse that the Bible starts with open, in the pictures.
    static var picked: VerseRef? { show == "verse" ? VerseRef("PSA", 23, 1) : nil }
    /// The book whose chapters the list starts with.
    static var openBook: Book? { show == "chapters" ? Bible.book("PSA") : nil }
    static var showsSource: Bool { show == "source" }
    static var showsDay: Bool { show == "journal-day" || show == "journal-ask" || show == "journaling-day" }
    /// The entries start with only those about gratitude.
    static var onlyGratitude: Bool { show == "entries-thanks" }
    /// How the made-up recording sounds, as it has no file.
    static let levels: [Float] = (0..<VoiceRecorder.bars).map { 0.5 + 0.35 * sin(Float($0) * 1.3) * cos(Float($0) * 0.4) }
    static var moodStep: Int { show == "mood-words" ? 1 : show == "mood-causes" ? 2 : 0 }
    /// "welcome" to "welcome-4"
    static var welcomePage: Int { show.hasPrefix("welcome-") ? (Int(show.suffix(1)) ?? 1) - 1 : 0 }
}
#else
import OasisCore

/// Where the screens start in the app itself.
enum Demo {
    static let picked: VerseRef? = nil
    static let openBook: Book? = nil
    static let showsSource = false
    static let query = "", showsDay = false, onlyGratitude = false, moodStep = 0, welcomePage = 0
    static let levels: [Float] = []
}
#endif
