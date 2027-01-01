import Foundation
import OasisCore
import Observation
import os

/// What is on the screen, and the parts that the screens share.
@Observable
final class AppModel {
    enum Tab: String, CaseIterable, Identifiable {
        case today, bible, journal, memorize
        var id: Self { self }
        var title: String { rawValue.capitalized }

        var icon: String {
            switch self {
            case .today: "house"
            case .bible: "book.closed"
            case .journal: "pencil.line"
            case .memorize: "circle.circle"
            }
        }
    }

    enum Sheet: Identifiable {
        case edit(TimeOfDay), entry(OasisCore.Entry), mood(MoodFor), settings, health, books, search, bookmarks, plan, choosePlan
        case prayer(PrayerEdit), person(PrayerFor.ID)

        var id: String {
            switch self {
            case .edit(let time): "edit.\(time.rawValue)"
            case .entry(let entry): "entry.\(entry.id)"
            case .mood: "mood"
            case .settings: "settings"
            case .health: "health"
            case .books: "books"
            case .search: "search"
            case .bookmarks: "bookmarks"
            case .plan: "plan"
            case .choosePlan: "choosePlan"
            case .prayer: "prayer"
            case .person(let id): "person.\(id)"
            }
        }
    }

    /// What a mood belongs to: what is being written, the open pause, or the pause that was just finished.
    enum MoodFor { case draft, session, pause }

    /// What the page about a prayer does: add one, go on with one in a pause, or change one.
    enum PrayerEdit { case new, keep(PrayerFor.ID), change(PrayerFor.ID) }

    enum JournalSide: String, CaseIterable, Identifiable {
        case write, entries, people
        var id: Self { self }
    }

    /// A finished pause, to show its tree.
    struct Finished: Equatable {
        let time: TimeOfDay
        let minutes: Int
        /// The entry that keeps the mood.
        var entry: UUID?
        var mood: Mood?
        /// Scripture read the plan, so its next reading shows.
        var hasReadPlan = false
    }

    var tab = Tab.today
    /// The keyboard is open, so the tab bar makes room.
    var isWriting = false
    var journalSide = JournalSide.write
    /// The journal shows its white page, and not a list.
    var isOnWhite: Bool {
        get { journalSide == .write }
        set { journalSide = newValue ? .write : .entries }
    }
    /// The first start shows what Oasis is.
    private(set) var isWelcoming: Bool
    var sheet: Sheet?
    /// The pause that is open on the home screen.
    var time: TimeOfDay
    private(set) var run: RunModel?
    private(set) var finished: Finished?
    /// The verse that is open to learn by heart.
    var memorizing: VerseRef?
    /// The verse that the Bible goes to next.
    var target: VerseRef?

    @ObservationIgnored let store: OasisStore
    @ObservationIgnored let reminders: Reminders
    @ObservationIgnored let health: HealthLog
    @ObservationIgnored let reader = BibleReader()
    @ObservationIgnored let settings: UserDefaults
    /// Takes and plays the journal's recordings.
    @ObservationIgnored let recorder: VoiceRecorder
    @ObservationIgnored let player: VoicePlayer
    /// The sound file whose words are being written out.
    private(set) var writingOut: String?
    @ObservationIgnored private let wordsOf: (URL?) async throws -> String
    /// Recordings that couldn't be written out. They get another try when the app opens again.
    @ObservationIgnored private var unheard: Set<String> = []
    @ObservationIgnored private let log = Logger(subsystem: "com.j23n.oasis", category: "recordings")
    /// None for made-up data.
    @ObservationIgnored let watch: WatchLink?
    @ObservationIgnored private let sound: SoundPlayer
    @ObservationIgnored private var lastQuiet: DateInterval?

    init(
        store: OasisStore, reminders: Reminders, health: HealthLog, settings: UserDefaults, sound: SoundPlayer, watch: WatchLink? = nil,
        wordsOf: @escaping (URL?) async throws -> String = Transcriber.words
    ) {
        self.store = store
        self.reminders = reminders
        self.health = health
        self.settings = settings
        self.sound = sound
        self.wordsOf = wordsOf
        recorder = VoiceRecorder(folder: store.recordings)
        player = VoicePlayer(folder: store.recordings)
        self.watch = watch
        time = store.current
        health.startOfToday = { store.startOfToday }
        isWelcoming = store.problem == nil && store.library.visits.isEmpty && !settings.bool(forKey: Self.welcomed)
        // What was said on the watch is written out here.
        watch?.didMerge = { [weak self] in self?.writeOut() }
    }

    private static let welcomed = "welcomed"

    func endWelcome() {
        settings.set(true, forKey: Self.welcomed)
        isWelcoming = false
    }

    static func start() -> AppModel {
        #if DEBUG
        if let demo = Demo.start() { return demo }
        #endif
        let settings = UserDefaults.standard
        var folder = URL.applicationSupportDirectory
        #if DEBUG
        // The interface tests keep theirs apart.
        if let name = settings.string(forKey: "library") { folder.append(path: name) }
        #endif
        let store = OasisStore(file: LibraryFile(folder: folder)), health = HealthLog(settings: settings)
        let watch = WatchLink(store: store, health: health, settings: settings, folder: folder)
        watch.start()
        return AppModel(
            store: store, reminders: Reminders(), health: health, settings: settings, sound: SoundPlayer(), watch: watch)
    }

    // MARK: Pauses

    func begin(_ time: TimeOfDay) {
        let checkIn = store.library.checkIn(time)
        start(Session(checkIn: checkIn, now: store.now), speaks: checkIn.speaks, look: time, readsPlan: store.library.readsPlan(time))
    }

    func practice(_ practice: Practice, verse: VerseRef? = nil) {
        start(Session(practice: practice, now: store.now), speaks: practice == .guided, look: time, verse: verse)
    }

    /// Reads on in the plan, outside of a pause.
    func readPlan() {
        let minutes = store.library.planMinutes(for: time)
        start(Session(practice: .scripture, minutes: minutes, now: store.now), speaks: false, look: time, readsPlan: true)
    }

    /// Prays for one person, or starts with how they are now.
    func pray(for person: PrayerFor.ID, asksFirst: Bool = false) {
        start(Session(practice: .prayer, now: store.now), speaks: false, look: time, person: person, asksFirst: asksFirst)
    }

    private func start(
        _ session: Session, speaks: Bool, look: TimeOfDay, verse: VerseRef? = nil, readsPlan: Bool = false, person: PrayerFor.ID? = nil,
        asksFirst: Bool = false
    ) {
        finished = nil
        sheet = nil
        let model = RunModel(
            session: session, speaks: speaks, look: look, learning: verse, readsPlan: readsPlan, onlyFor: person, asksFirst: asksFirst,
            store: store, sound: sound, recorder: recorder, reminders: reminders, settings: settings)
        run = model
        model.begin()
    }

    func endRun(isDone: Bool) {
        guard let run else { return }
        if isDone, let time = run.session.time {
            store.change { $0.finish(time, on: run.day) }
            finished = Finished(time: time, minutes: 0, entry: run.lastEntry)
        }
        lastQuiet = run.end()
        if let time = finished?.time {
            // A mood from the journal page shows here too, so that nobody replaces it without seeing it.
            let entry = store.library.entries.first { $0.id == finished?.entry }
            let minutes = DayFact.minutes(of: lastQuiet.map { [$0] } ?? [])
            finished = Finished(time: time, minutes: minutes, entry: entry?.id, mood: entry?.mood, hasReadPlan: run.plan != nil)
        }
        self.run = nil
        // After a pause, its last screen leads there.
        if isDone, finished == nil, run.plan != nil, store.library.hasFinishedPlan { sheet = .plan }
        saveQuiet()
    }

    /// Adds the last pause to Apple Health, once, if that is on.
    func saveQuiet() {
        guard health.isSaving(.minutes), let session = lastQuiet else { return }
        lastQuiet = nil
        Task { await health.save(session) }
    }

    func closeFinished() {
        finished = nil
        time = store.current
    }

    // MARK: The journal

    /// What is being written, or an empty page with the next question.
    var draft: OasisCore.Entry {
        get { store.library.draft ?? OasisCore.Entry(title: Content.prompt(store.library.prompt), text: "", date: store.now) }
        set { store.change { $0.draft = newValue } }
    }

    /// Starts an entry about a verse. What was being written before is kept as an entry of its own.
    func write(about verse: VerseRef) {
        store.change { library in
            library.finishDraft(at: store.now)
            library.draft = OasisCore.Entry(title: Self.title(about: verse), text: "", date: store.now, verse: verse)
        }
        sheet = nil
        tab = .journal
        isOnWhite = true
    }

    private static func title(about verse: VerseRef) -> String { "On \(Bible.name(verse))" }

    /// Turns the page to gratitude, or back to its question. What is written stays.
    func toggleGratitude() {
        var entry = draft
        if entry.kind == .gratitude {
            entry.kind = .journal
            entry.title = entry.fact?.question ?? entry.verse.map(Self.title) ?? Content.prompt(store.library.prompt)
        } else {
            entry.kind = .gratitude
            entry.title = OasisCore.Entry.thanks
        }
        draft = entry
    }

    /// Keeps the page as an entry, and turns to the next question.
    func saveDraft() {
        store.change { library in
            let isPrompt = library.draft?.title == Content.prompt(library.prompt)
            if library.finishDraft(at: store.now), isPrompt { library.prompt += 1 }
        }
        store.saveNow()
    }

    func set(_ mood: Mood, for place: MoodFor) {
        switch place {
        case .draft: draft.mood = mood
        case .session:
            guard let run else { return }
            if run.step == .gratitude { run.thanks.mood = mood } else { run.journal.mood = mood }
        case .pause:
            guard var finished else { return }
            finished.mood = mood
            store.change { library in
                if var entry = library.entries.first(where: { $0.id == finished.entry }) {
                    entry.mood = mood
                    library.save(entry)
                } else {
                    let entry = OasisCore.Entry(title: "After \(finished.time.title)", text: "", date: store.now, mood: mood)
                    library.save(entry)
                    finished.entry = entry.id
                }
            }
            self.finished = finished
        }
        Task { await health.save(mood, at: store.now) }
    }

    // MARK: Recordings

    /// Listens, and hands the recording to `keep` when it ends in any way but being thrown away.
    func record(keep: @escaping (Recording) -> Void) {
        player.stop()
        sound.stop()
        Task { [weak self] in
            await self?.recorder.start { [weak self] recording in
                keep(recording)
                guard let self else { return }
                run?.keepWords()
                store.saveNow()
                writeOut()
            }
        }
    }

    /// Adds the words of each new recording to its entry, one after the other. Those from the watch have none either.
    func writeOut() {
        guard writingOut == nil, store.problem == nil, let next = nextToWriteOut else { return }
        writingOut = next.file
        Task {
            while let recording = nextToWriteOut {
                writingOut = recording.file
                do {
                    let words = try await wordsOf(store.recordings?.url(of: recording))
                    store.change { $0.writeOut(words, of: recording) }
                    run?.writeOut(words, of: recording)
                } catch {
                    unheard.insert(recording.file)
                    log.error("A recording can't be written out: \((error as NSError).domain, privacy: .public) \((error as NSError).code)")
                }
            }
            writingOut = nil
        }
    }

    private var nextToWriteOut: Recording? { store.library.unwritten.first { !unheard.contains($0.file) } }

    // MARK: Prayers

    func tidyPrayers() {
        let day = store.today, calendar = store.calendar
        store.change { $0.tidyPrayers(on: day, in: calendar) }
    }

    func save(_ edit: PrayerEdit, name: String, ask: String, span: Prayer.Span, until: Day) {
        let day = store.today, calendar = store.calendar
        switch edit {
        case .new:
            let id = store.change { $0.pray(for: name, ask: ask, span: span, until: until, on: day, in: calendar) }
            if let id { run?.add(id) }
            sheet = nil
        case .keep(let id):
            store.change { $0.keepPraying(for: id, name: name, ask: ask, span: span, until: until, on: day, in: calendar) }
            run?.keepPraying()
            sheet = nil
        case .change(let id):
            store.change { $0.changePrayer(for: id, name: name, ask: ask, span: span, until: until, on: day, in: calendar) }
            sheet = .person(id)
        }
        store.saveNow()
    }

    // MARK: Coming and going

    func leaveForeground() {
        recorder.stop()
        player.stop()
        store.saveNow()
    }

    func enterForeground() async {
        if store.problem == .closed { store.load() }
        watch?.merge()
        unheard = []
        writeOut()
        if run == nil, finished == nil, sheet == nil {
            time = store.current
            tidyPrayers()
        }
        health.refresh()
        await reminders.refresh()
        reminders.update(for: store.library.checkIns)
    }

    func open(_ verse: VerseRef) {
        sheet = nil
        target = verse
        tab = .bible
    }

    func memorize(_ verse: VerseRef) {
        sheet = nil
        memorizing = verse
        tab = .memorize
    }

    func open(reminder time: TimeOfDay) {
        guard run == nil else { return }
        finished = nil
        sheet = nil
        tab = .today
        self.time = time
    }

    // MARK: Offers, each made once and only after a pause

    enum Offer: String { case reminders, health, day }

    var offer: Offer? {
        if reminders.permission == .unknown, !settings.bool(forKey: "offered.reminders") { return .reminders }
        if health.isAvailable, !health.isSaving(.minutes), !settings.bool(forKey: "offered.health") { return .health }
        return nil
    }

    /// The journal may ask once if it can look at the day.
    var asksForDay: Bool { health.isAvailable && health.reading.isEmpty && !settings.bool(forKey: "offered.day") }

    func settle(_ offer: Offer) { settings.set(true, forKey: "offered.\(offer.rawValue)") }
}
