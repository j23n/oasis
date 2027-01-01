import Foundation

/// What happened to a prayer on the watch. It names the prayer and not only the person, so one that
/// comes late can't end a newer prayer. Coming twice makes no difference.
public struct PrayerChange: Codable, Equatable, Sendable {
    public enum What: Codable, Equatable, Sendable {
        /// Someone new, or a new prayer for a person with this name.
        case added(person: PrayerFor.ID, name: String, span: Prayer.Span, until: Day?)
        /// The name came up.
        case cameUp
        /// Oasis asked how it is.
        case asked
        /// It goes on for this long.
        case lasts(span: Prayer.Span, until: Day?)
        case rested
        case answered
    }

    public let prayer: Prayer.ID
    public let day: Day
    public let what: What

    init(prayer: Prayer.ID, day: Day, what: What) {
        self.prayer = prayer
        self.day = day
        self.what = what
    }
}

extension Library {
    /// Says what happened to the open prayer of a person, if there is one.
    public func change(_ id: PrayerFor.ID, _ what: PrayerChange.What, on day: Day) -> PrayerChange? {
        person(id)?.open.map { PrayerChange(prayer: $0.id, day: day, what: what) }
    }

    /// Someone who was named on the watch, where a prayer has no words of its own. A person who is
    /// prayed for already goes on for the new time. A blank name adds nothing.
    public func adding(_ name: String, span: Prayer.Span, on day: Day, in calendar: Calendar) -> PrayerChange? {
        let name = name.trimmed
        guard !name.isEmpty else { return nil }
        var prayer = Prayer()
        prayer.last(span, until: nil, from: day, in: calendar)
        if let person = person(named: name), let open = person.open {
            return PrayerChange(prayer: open.id, day: day, what: .lasts(span: span, until: prayer.until))
        }
        return PrayerChange(
            prayer: prayer.id, day: day,
            what: .added(person: person(named: name)?.id ?? UUID(), name: name, span: span, until: prayer.until))
    }

    /// Goes on praying for as long as before. A day that is over makes room for a few more weeks.
    public func keeping(_ id: PrayerFor.ID, on day: Day, in calendar: Calendar) -> PrayerChange? {
        guard var prayer = person(id)?.open else { return nil }
        if prayer.span == .aWhile || prayer.isWaiting(on: day) { prayer.last(.aWhile, until: nil, from: day, in: calendar) }
        return PrayerChange(prayer: prayer.id, day: day, what: .lasts(span: prayer.span, until: prayer.until))
    }

    public mutating func take(_ change: PrayerChange, at date: Date) {
        if case .added(let person, let name, let span, let until) = change.what {
            return add(person, name: name, span: span, until: until, from: change)
        }
        for person in prayers.indices {
            guard let index = prayers[person].prayers.firstIndex(where: { $0.id == change.prayer }) else { continue }
            var prayer = prayers[person].prayers[index]
            switch change.what {
            case .added: break
            case .cameUp: if prayer.isOpen { prayer.prayed = max(prayer.prayed ?? date, date) }
            // It may go on already, when the answer came first.
            case .asked: if prayer.isWaiting(on: change.day) { prayer.asked = prayer.asked ?? change.day }
            case .lasts(let span, let until):
                // Without an answer it comes to rest by itself. An answer that arrives later counts.
                let restedByItself = prayer.outcome == .rested && prayer.ended.map { $0 <= change.day } == true
                guard prayer.isOpen || restedByItself && index == prayers[person].prayers.indices.last else { return }
                prayer.outcome = nil
                prayer.ended = nil
                prayer.asked = nil
                prayer.span = span
                prayer.until = until
            case .rested: if prayer.isOpen { prayer.end(.rested, on: change.day) }
            case .answered: if prayer.outcome != .answered { prayer.end(.answered, on: change.day) }
            }
            prayers[person].prayers[index] = prayer
            return
        }
    }

    private mutating func add(_ id: PrayerFor.ID, name: String, span: Prayer.Span, until: Day?, from change: PrayerChange) {
        guard !prayers.contains(where: { $0.prayers.contains { $0.id == change.prayer } }) else { return }
        let prayer = Prayer(id: change.prayer, span: span, until: until)
        guard let index = prayers.firstIndex(where: { $0.id == id }) ?? prayers.firstIndex(where: { $0.isNamed(name) }) else {
            return prayers.append(PrayerFor(id: id, name: name, prayers: [prayer]))
        }
        if let open = prayers[index].open {
            // The iPhone has a prayer for them that the watch didn't know yet. Its words stay.
            take(PrayerChange(prayer: open.id, day: change.day, what: .lasts(span: span, until: until)), at: .distantPast)
        } else {
            prayers[index].prayers.append(prayer)
        }
    }

    /// The people whose prayers are open, for the watch: without what is over, and with long words cut.
    var prayersForTheWatch: [PrayerFor] {
        prayers.compactMap { person in
            person.open.map { prayer in
                var prayer = prayer
                prayer.ask = String(prayer.ask.prefix(Self.lettersOnTheWatch))
                return PrayerFor(id: person.id, name: String(person.name.prefix(Self.lettersOnTheWatch)), prayers: [prayer])
            }
        }
        // All of them have to fit in one message. Who came up last can wait.
        .sorted { ($0.open?.prayed ?? .distantPast) < ($1.open?.prayed ?? .distantPast) }
        .prefix(Self.peopleOnTheWatch).map(\.self)
    }

    static let peopleOnTheWatch = 50, lettersOnTheWatch = 120

    /// Makes the watch's people like the iPhone's. They are in a library of their own there, because
    /// the watch face can read the other one.
    public mutating func followPrayers(_ snapshot: WatchSnapshot, waiting: [Handover]) {
        // They say when a day begins.
        for checkIn in snapshot.checkIns { update(checkIn) }
        prayers = snapshot.prayers
        for handover in waiting {
            if let change = handover.prayer { take(change, at: handover.date) }
        }
    }
}
