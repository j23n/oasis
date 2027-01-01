import Foundation
import OasisCore
import Observation
import WidgetKit

/// What is on the watch's screen, and the parts that the screens share.
@Observable
final class WatchModel {
    /// A finished pause, to show its tree.
    struct Finished: Equatable {
        let time: TimeOfDay
        /// What was spoken on the way.
        var entry: OasisCore.Entry?
        var mood: Mood?
    }

    private(set) var run: WatchRun?
    private(set) var finished: Finished?
    /// The pause that someone chose. Otherwise it is the one that fits the time.
    private var chosen: TimeOfDay?
    /// Moves on with the clock, so that the screen shows the right pause.
    private(set) var now: Date

    let store: OasisStore
    /// The people to pray for. Nothing else of this library is used.
    @ObservationIgnored private let people: OasisStore
    let phone: PhoneLink
    let reminders: Reminders
    @ObservationIgnored private let health: WatchHealth
    @ObservationIgnored private let settings: UserDefaults
    @ObservationIgnored let isDemo: Bool

    init(
        store: OasisStore, people: OasisStore, phone: PhoneLink, reminders: Reminders, health: WatchHealth, settings: UserDefaults,
        isDemo: Bool = false
    ) {
        self.store = store
        self.people = people
        self.phone = phone
        self.reminders = reminders
        self.health = health
        self.settings = settings
        self.isDemo = isDemo
        now = store.now
    }

    static func start() -> WatchModel {
        #if DEBUG
        if let demo = WatchDemo.start() { return demo }
        #endif
        let settings = UserDefaults.standard
        let store = OasisStore(file: WatchFolder.file)
        let people = OasisStore(file: WatchFolder.people)
        // They are only a copy of what the iPhone has, which comes again.
        for copy in [store, people] where copy.problem == .damaged { copy.startFresh() }
        store.didSave = { WidgetCenter.shared.reloadAllTimelines() }
        let phone = PhoneLink(store: store, people: people, settings: settings, folder: .applicationSupportDirectory)
        phone.start()
        return WatchModel(
            store: store, people: people, phone: phone, reminders: Reminders(), health: WatchHealth(), settings: settings)
    }

    var time: TimeOfDay { chosen ?? store.library.current(at: store.minute, on: store.library.day(at: now, in: store.calendar)) }
    func isDone(_ time: TimeOfDay) -> Bool { store.library.isDone(time, on: store.today) }

    /// The daily verse. It goes by `now`, so that it changes when the watch is raised on a new day.
    var reading: Passage {
        Content.reading(for: time, on: store.library.day(at: now, in: store.calendar), in: store.calendar)
    }

    func choose(_ time: TimeOfDay) { chosen = time }

    // MARK: Pauses

    func begin(_ time: TimeOfDay) { start(Session(checkIn: store.library.checkIn(time).onWatch, now: store.now), look: time) }
    func practice(_ practice: Practice) { start(Session(practice: practice, now: store.now), look: time) }

    private func start(_ session: Session, look: TimeOfDay) {
        let model = WatchRun(session: session, look: look, store: store, people: people, phone: phone, isDemo: isDemo)
        run = model
        model.begin()
    }

    func endRun(isDone: Bool) {
        guard let run else { return }
        let quiet = run.end()
        if isDone, let time = run.session.time {
            store.change { $0.finish(time, on: run.day) }
            store.saveNow()
            phone.handOver(visit: Visit(day: run.day, time: time))
            finished = Finished(time: time, entry: run.entry)
        }
        self.run = nil
        chosen = nil
        if phone.isSavingMinutes, let quiet { Task { await health.save(quiet) } }
    }

    /// Adds a mood to what was spoken in the pause, or keeps it on its own.
    func set(_ mood: Mood) {
        guard var finished else { return }
        let spoken = finished.entry
        let entry = OasisCore.Entry(
            id: spoken?.id ?? UUID(), kind: spoken?.kind ?? .journal, title: spoken?.title ?? "After \(finished.time.title)",
            text: "", date: spoken?.date ?? store.now, mood: mood)
        phone.handOver(entry: entry)
        finished.entry = entry
        finished.mood = mood
        self.finished = finished
        if phone.isSavingMoods { Task { await health.save(mood, at: store.now) } }
    }

    func closeFinished() {
        finished = nil
        now = store.now
    }

    // MARK: Coming and going

    func enterForeground() async {
        now = store.now
        if store.problem != nil { store.load() }
        // The names can't be read or written while the watch is locked.
        if people.problem != nil || people.isUnsaved {
            if people.problem != nil { people.load() }
            phone.followAgain()
        }
        run?.enterForeground()
        await reminders.refresh()
        reminders.update(for: store.library.checkIns)
    }

    func open(reminder time: TimeOfDay) {
        guard run == nil else { return }
        finished = nil
        chosen = time
    }

    /// Asked once, after a pause.
    var offersReminders: Bool { reminders.permission == .unknown && !settings.bool(forKey: "offered.reminders") }

    func answerReminders(_ isWanted: Bool) async {
        settings.set(true, forKey: "offered.reminders")
        if isWanted { await reminders.ask(for: store.library.checkIns) }
    }
}
