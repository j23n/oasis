import Foundation
import OasisCore
import Observation

/// What is on the screen, and the parts that the screens share.
@Observable
final class AppModel {
    enum Tab: String, CaseIterable, Identifiable {
        case oasis, practices, bible, journal
        var id: Self { self }
        var title: String { rawValue.capitalized }
    }

    enum Sheet: Identifiable {
        case edit(TimeOfDay), entry(OasisCore.Entry), settings, books, search, kept

        var id: String {
            switch self {
            case .edit(let time): "edit.\(time.rawValue)"
            case .entry(let entry): "entry.\(entry.id)"
            case .settings: "settings"
            case .books: "books"
            case .search: "search"
            case .kept: "kept"
            }
        }
    }

    /// A finished check-in, to show its tree.
    struct Finished: Equatable { let time: TimeOfDay }

    var tab = Tab.oasis
    var sheet: Sheet?
    /// The check-in that the home screen shows, and that gives the other screens their color.
    var time: TimeOfDay
    private(set) var run: RunModel?
    private(set) var finished: Finished?
    /// The verse that the Bible goes to next.
    var target: VerseRef?

    @ObservationIgnored let store: OasisStore
    @ObservationIgnored let reminders: Reminders
    @ObservationIgnored let health: HealthLog
    @ObservationIgnored let reader = BibleReader()
    @ObservationIgnored let settings: UserDefaults
    @ObservationIgnored private let sound: SoundPlayer
    @ObservationIgnored private var lastQuiet: [DateInterval] = []

    init(store: OasisStore, reminders: Reminders, health: HealthLog, settings: UserDefaults, sound: SoundPlayer) {
        self.store = store
        self.reminders = reminders
        self.health = health
        self.settings = settings
        self.sound = sound
        time = store.current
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
        return AppModel(
            store: OasisStore(file: LibraryFile(folder: folder)), reminders: Reminders(),
            health: HealthLog(settings: settings), settings: settings, sound: SoundPlayer())
    }

    // MARK: Check-ins

    func begin(_ time: TimeOfDay) {
        let checkIn = store.library.checkIn(time)
        start(Session(checkIn: checkIn, now: store.now), speaks: checkIn.speaks, look: time)
    }

    func practice(_ practice: Practice, verse: VerseRef? = nil) {
        start(Session(practice: practice, now: store.now), speaks: practice == .guided, look: time, verse: verse)
    }

    private func start(_ session: Session, speaks: Bool, look: TimeOfDay, verse: VerseRef? = nil) {
        finished = nil
        sheet = nil
        let model = RunModel(
            session: session, speaks: speaks, look: look, learning: verse,
            store: store, sound: sound, reminders: reminders)
        run = model
        model.begin()
    }

    func endRun(isDone: Bool) {
        guard let run else { return }
        if isDone, let time = run.session.time {
            let today = store.today
            store.change { $0.finish(time, on: today) }
            finished = Finished(time: time)
        }
        lastQuiet = run.end()
        self.run = nil
        saveQuiet()
    }

    /// Adds the last check-in to Apple Health, once, if that is on.
    func saveQuiet() {
        guard health.isOn else { return }
        let stretches = lastQuiet
        lastQuiet = []
        Task { await health.save(stretches) }
    }

    func closeFinished() {
        finished = nil
        time = store.current
    }

    // MARK: Coming and going

    func enterForeground() async {
        if store.problem == .closed { store.load() }
        if run == nil, finished == nil, sheet == nil { time = store.current }
        health.refresh()
        await reminders.refresh()
        reminders.update(for: store.library.checkIns)
    }

    func open(_ verse: VerseRef) {
        sheet = nil
        target = verse
        tab = .bible
    }

    func open(reminder time: TimeOfDay) {
        guard run == nil else { return }
        finished = nil
        sheet = nil
        tab = .oasis
        self.time = time
    }

    // MARK: Offers, each made once and only after a check-in

    enum Offer: String { case reminders, health }

    var offer: Offer? {
        if reminders.permission == .unknown, !settings.bool(forKey: "offered.reminders") { return .reminders }
        if health.isAvailable, !health.isOn, !settings.bool(forKey: "offered.health") { return .health }
        return nil
    }

    func settle(_ offer: Offer) { settings.set(true, forKey: "offered.\(offer.rawValue)") }
}
