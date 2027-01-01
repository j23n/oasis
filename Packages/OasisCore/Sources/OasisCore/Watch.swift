import Foundation

/// What the iPhone tells the watch. The names of the people to pray for are in it, and what is asked
/// for them. Nothing else of the journal is.
public struct WatchSnapshot: Codable, Equatable, Sendable {
    public let checkIns: [CheckIn]
    /// The latest days of each pause, as many as a tree needs to be grown.
    public let visits: [TimeOfDay: [Day]]
    public let prompt: Int
    /// Only those whose prayers are open.
    public let prayers: [PrayerFor]
    /// What the person lets Oasis save in Apple Health.
    public let savesMinutes: Bool
    public let savesMoods: Bool
    /// The handovers that are safe on the iPhone, so that the watch can let go of them.
    public let received: [UUID]

    public init(_ library: Library, savesMinutes: Bool, savesMoods: Bool, received: [UUID]) {
        checkIns = library.checkIns
        visits = Dictionary(grouping: library.visits, by: \.time).mapValues { Array($0.map(\.day).sorted().suffix(Growth.full)) }
        prompt = library.prompt
        prayers = library.prayersForTheWatch
        self.savesMinutes = savesMinutes
        self.savesMoods = savesMoods
        self.received = received
    }
}

/// Something that was finished on the watch and belongs in the iPhone's library.
public struct Handover: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let date: Date
    public let visit: Visit?
    public let entry: Entry?
    public let prayer: PrayerChange?

    public init(id: UUID = UUID(), date: Date, visit: Visit? = nil, entry: Entry? = nil, prayer: PrayerChange? = nil) {
        self.id = id
        self.date = date
        self.visit = visit
        self.entry = entry
        self.prayer = prayer
    }
}

extension Library {
    /// Adds what the watch handed over. The parts of one entry can come one by one, and in any order.
    public mutating func take(_ handover: Handover) {
        if let visit = handover.visit { finish(visit.time, on: visit.day) }
        if let prayer = handover.prayer { take(prayer, at: handover.date) }
        guard let new = handover.entry else { return }
        if var entry = entries.first(where: { $0.id == new.id }) {
            entry.recording = entry.recording ?? new.recording
            entry.mood = new.mood ?? entry.mood
            save(entry)
        } else {
            if new.title == Content.prompt(prompt) { prompt += 1 }
            save(new)
        }
    }
}

/// Handovers on their way: what the watch still has to send, and on the iPhone what came while it was
/// locked. Each is a small file, with its sound beside it.
public struct HandoverFolder: Sendable {
    public let url: URL

    public init(url: URL) { self.url = url }

    private func file(_ id: UUID, _ type: String) -> URL { url.appending(path: "\(id.uuidString).\(type)") }

    /// Moves the sound in, and then writes the handover. On the iPhone both can be written while it is
    /// locked, and only be read when it isn't. The watch sends them while it is charging, so there they
    /// have the usual protection.
    public func add(_ handover: Handover, sound: URL? = nil) throws {
        let files = FileManager.default
        try files.createDirectory(at: url, withIntermediateDirectories: true)
        if let sound {
            let target = file(handover.id, "m4a")
            if files.fileExists(atPath: target.path) { try files.removeItem(at: target) }
            try files.moveItem(at: sound, to: target)
            #if os(iOS)
            try? files.setAttributes([.protectionKey: FileProtectionType.completeUnlessOpen], ofItemAtPath: target.path)
            #endif
        }
        var options: Data.WritingOptions = .atomic
        #if os(iOS)
        options.insert(.completeFileProtectionUnlessOpen)
        #endif
        try JSONEncoder().encode(handover).write(to: file(handover.id, "json"), options: options)
    }

    /// Oldest first. One that can't be read now is left for later.
    public func all() -> [Handover] {
        let files = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }
            .compactMap { try? JSONDecoder().decode(Handover.self, from: Data(contentsOf: $0)) }
            .sorted { $0.date < $1.date }
    }

    public func sound(of handover: Handover) -> URL? {
        let sound = file(handover.id, "m4a")
        return FileManager.default.fileExists(atPath: sound.path) ? sound : nil
    }

    public func remove(_ id: UUID) {
        for type in ["json", "m4a"] { try? FileManager.default.removeItem(at: file(id, type)) }
    }
}

/// What a watch face shows from one moment on.
public struct Glance: Equatable, Sendable {
    public let date: Date
    public let time: TimeOfDay
    /// When the pause is, in minutes after midnight.
    public let minute: Int
    /// How long it takes on the watch.
    public let length: Int
    /// Its time has come.
    public let isNow: Bool
    /// Nothing else is left today.
    public let isDone: Bool
}

extension Library {
    public func glance(at date: Date, in calendar: Calendar) -> Glance {
        let parts = calendar.dateComponents([.hour, .minute], from: date), day = day(at: date, in: calendar)
        let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        let checkIn = checkIn(current(at: minute, on: day)).onWatch, isDone = isDone(checkIn.time, on: day)
        func elapsed(_ minute: Int) -> Int { (minute - dayStart + 24 * 60) % (24 * 60) }
        return Glance(
            date: date, time: checkIn.time, minute: checkIn.minute, length: checkIn.total,
            isNow: !isDone && elapsed(checkIn.minute) <= elapsed(minute), isDone: isDone)
    }

    /// The glance of now, and one for each change in the next day.
    public func glances(from date: Date, in calendar: Calendar) -> [Glance] {
        let minutes = Set(checkIns.flatMap { [$0.minute, ($0.minute - 60 + 24 * 60) % (24 * 60)] } + [dayStart])
        let changes = minutes.compactMap { minute in
            calendar.nextDate(
                after: date, matching: DateComponents(hour: minute / 60, minute: minute % 60), matchingPolicy: .nextTime)
        }
        return ([date] + changes.sorted()).map { glance(at: $0, in: calendar) }
    }
}

/// The names that both apps use for what they send.
public enum WatchKey {
    public static let snapshot = "snapshot", handover = "handover", id = "id"
}
