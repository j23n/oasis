import Foundation
import OasisCore
import Observation
import os

/// Holds the library and saves every change.
@Observable
final class OasisStore {
    private(set) var library = Library()
    /// Set while the file can't be read. Nothing is saved then.
    private(set) var problem: LibraryFile.Problem?
    /// The last change couldn't be saved.
    private(set) var isUnsaved = false

    let calendar: Calendar
    /// The journal's sound files. None for made-up data.
    let recordings: RecordingFolder?
    /// Called after each time the library was saved.
    @ObservationIgnored var didSave: () -> Void = {}
    private let file: LibraryFile?
    private let clock: () -> Date
    @ObservationIgnored private var saving: Task<Void, Never>?
    /// Sound files whose entries are gone. They go when that is saved.
    @ObservationIgnored private var unused: Set<String> = []
    @ObservationIgnored private let log = Logger(subsystem: "com.j23n.oasis", category: "library")

    init(file: LibraryFile, calendar: Calendar = .current, clock: @escaping () -> Date = { Date() }) {
        self.file = file
        recordings = RecordingFolder(folder: file.url.deletingLastPathComponent())
        self.calendar = calendar
        self.clock = clock
        load()
    }

    /// A library that is never saved, for made-up data.
    init(library: Library, calendar: Calendar = .current, clock: @escaping () -> Date) {
        file = nil
        recordings = nil
        self.library = library
        self.calendar = calendar
        self.clock = clock
    }

    var now: Date { clock() }
    /// The day that the pauses belong to. It ends in the night, not at midnight.
    var today: Day { library.day(at: now, in: calendar) }
    /// When it began.
    var startOfToday: Date {
        let noon = today.date(in: calendar), minute = library.dayStart
        return calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: noon) ?? noon
    }

    var minute: Int {
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    /// The check-in that fits the time of day.
    var current: TimeOfDay { library.current(at: minute, on: today) }

    func load() {
        guard let file else { return }
        do throws(LibraryFile.Problem) {
            library = try file.load()
            problem = nil
        } catch {
            problem = error
            log.error("The library can't be read: \(String(describing: error), privacy: .public)")
        }
    }

    /// Keeps the damaged file and starts with a new one.
    func startFresh() {
        do {
            try file?.setAside(at: now)
            library = Library()
            problem = nil
        } catch {
            log.error("The damaged file can't be moved.")
        }
    }

    @discardableResult
    func change<Result>(_ edit: (inout Library) -> Result) -> Result {
        let before = library
        let result = edit(&library)
        if library != before {
            unused.formUnion(before.recordings.subtracting(library.recordings))
            saveSoon()
        }
        return result
    }

    /// Typing makes a change for each letter, so it waits a moment.
    private func saveSoon() {
        saving?.cancel()
        saving = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            if !Task.isCancelled { self?.saveNow() }
        }
    }

    func saveNow() {
        saving?.cancel()
        saving = nil
        guard let file, problem == nil else { return }
        do {
            try file.save(library)
            isUnsaved = false
            recordings?.remove(unused.subtracting(library.recordings))
            unused = []
            didSave()
        } catch {
            isUnsaved = true
            log.error("The library can't be saved.")
        }
    }

    /// The time of a check-in in the way that the person's region writes it.
    func label(minute: Int) -> String {
        let start = calendar.startOfDay(for: now)
        let date = calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: start) ?? start
        return date.formatted(date: .omitted, time: .shortened)
    }

    /// "Today", "Yesterday", "Thursday" or "Dec 3". It stands next to the time, so it goes by the calendar.
    func label(day date: Date) -> String {
        let days = Day(now, in: calendar).number(in: calendar) - Day(date, in: calendar).number(in: calendar)
        switch days {
        case 0: return "Today"
        case 1: return "Yesterday"
        case 2...6: return date.formatted(.dateTime.weekday(.wide))
        default: return date.formatted(.dateTime.month(.abbreviated).day())
        }
    }
}
