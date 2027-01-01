import Foundation

/// What someone asks for a person, and for how long.
public struct Prayer: Codable, Equatable, Sendable, Identifiable {
    /// How long a prayer comes up. The raw values are stored, so they never change.
    public enum Span: String, Codable, CaseIterable, Sendable, Identifiable {
        /// Gone tomorrow.
        case today
        /// Four weeks. Then Oasis asks once how it is.
        case aWhile = "while"
        /// Until a day, such as an interview. Then Oasis asks once how it went.
        case until
        /// Oasis never asks.
        case always

        public var id: Self { self }

        public var title: String {
            switch self {
            case .today: "Just today"
            case .aWhile: "For a while"
            case .until: "Until a day"
            case .always: "Always"
            }
        }
    }

    public enum Outcome: String, Codable, Sendable { case answered, rested }

    static let daysOfAWhile = 28

    public let id: UUID
    /// Empty when it is only the name.
    public internal(set) var ask: String
    public internal(set) var span: Span
    /// The last day that it comes up. None for always.
    public internal(set) var until: Day?
    /// The day that Oasis asked how it is. It asks once.
    public internal(set) var asked: Day?
    /// When it last came up. It only decides who is next, and is never shown.
    public internal(set) var prayed: Date?
    /// None while it is open.
    public internal(set) var outcome: Outcome?
    public internal(set) var ended: Day?
    /// What happened, in the person's own words.
    public internal(set) var note: String?

    public var isOpen: Bool { outcome == nil }

    init(id: UUID = UUID(), ask: String = "", span: Span = .aWhile, until: Day? = nil, outcome: Outcome? = nil) {
        self.id = id
        self.ask = ask
        self.span = span
        self.until = until
        self.outcome = outcome
    }

    /// It comes up in the pauses of this day.
    public func isActive(on day: Day) -> Bool { isOpen && until.map { day <= $0 } ?? true }

    /// Its time is over, and nobody has said yet how it is.
    public func isWaiting(on day: Day) -> Bool { isOpen && !isActive(on: day) }

    mutating func last(_ span: Span, until last: Day?, from day: Day, in calendar: Calendar) {
        self.span = span
        asked = nil
        until = switch span {
        case .today: day
        case .aWhile: day.adding(Self.daysOfAWhile - 1, in: calendar)
        case .until: max(last ?? day, day)
        case .always: nil
        }
    }

    mutating func end(_ outcome: Outcome, on day: Day) {
        self.outcome = outcome
        ended = day
    }
}

/// Someone to pray for. The person stays when a prayer for them is over.
public struct PrayerFor: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public internal(set) var name: String
    /// From the first to the latest. Only the latest can be open.
    public internal(set) var prayers: [Prayer]

    init(id: UUID = UUID(), name: String, prayers: [Prayer]) {
        self.id = id
        self.name = name
        self.prayers = prayers
    }

    func isNamed(_ name: String) -> Bool { self.name.lowercased() == name.lowercased() }

    /// What is asked for them now.
    public var open: Prayer? { prayers.last.flatMap { $0.isOpen ? $0 : nil } }
    /// The prayers that are over, the latest first.
    public var past: [Prayer] { prayers.filter { !$0.isOpen }.reversed() }

    private enum CodingKeys: String, CodingKey { case id, name, prayers }
    private enum EarlierKeys: String, CodingKey { case answered }

    /// Version 1 kept only a name, and if the prayer was answered.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        if let prayers = try values.decodeIfPresent([Prayer].self, forKey: .prayers) {
            self.prayers = prayers
        } else {
            let isAnswered = try decoder.container(keyedBy: EarlierKeys.self).decodeIfPresent(Bool.self, forKey: .answered) ?? false
            // The same id each time that the file is opened.
            prayers = [Prayer(id: id, outcome: isAnswered ? .answered : nil)]
        }
    }
}

/// The step of a pause that prays for a few people, one at a time. It only says what is on the
/// screen. The library keeps what changes.
public struct PrayerRound: Equatable, Sendable {
    public enum Page: Hashable, Sendable {
        case name(PrayerFor.ID)
        /// "How is Ruth now?"
        case change(PrayerFor.ID)
        case thanks(PrayerFor.ID)
        case anyoneElse
    }

    public private(set) var names: [PrayerFor.ID]
    public private(set) var page: Page
    private var index = 0

    /// Starts with the question about a prayer whose time is over, if there is one.
    public init(names: [PrayerFor.ID], asksAbout person: PrayerFor.ID? = nil) {
        self.names = names.filter { $0 != person }
        page = .anyoneElse
        page = person.map(Page.change) ?? now
    }

    private var now: Page { index < names.count ? .name(names[index]) : .anyoneElse }

    /// Which of the names it is, from 0.
    public var place: Int? { if case .name = page { index } else { nil } }

    /// After a name, and after "Not now".
    public mutating func next() {
        if case .name = page { index += 1 }
        page = now
    }

    public mutating func somethingChanged() {
        if case .name(let person) = page { page = .change(person) }
    }

    public mutating func giveThanks() {
        if case .change(let person) = page { page = .thanks(person) }
    }

    /// Goes on with this person, who is the next name if they weren't one yet.
    public mutating func keepPraying() {
        guard case .change(let person) = page else { return }
        if !names.contains(person) { names.insert(person, at: index) }
        page = now
    }

    /// Someone who came to mind at the end comes up right away.
    public mutating func add(_ person: PrayerFor.ID) {
        guard page == .anyoneElse, !names.contains(person) else { return }
        names.append(person)
        page = now
    }

    /// The prayer is over, so the name doesn't come up again.
    public mutating func leave() {
        switch page {
        case .change(let person), .thanks(let person): names.removeAll { $0 == person }
        case .name, .anyoneElse: return
        }
        page = now
    }
}

extension Library {
    /// How many names a pause brings up.
    public static let namesInAPause = 3
    /// A day that is this near brings a name up first.
    static let near = 3

    public func person(_ id: PrayerFor.ID) -> PrayerFor? { prayers.first { $0.id == id } }
    func person(named name: String) -> PrayerFor? { prayers.first { $0.isNamed(name) } }

    /// The people to pray for in a pause: first who has a day near and hasn't come up today, then
    /// whoever hasn't come up for the longest.
    public func names(on day: Day, in calendar: Calendar) -> [PrayerFor.ID] {
        func order(_ prayer: Prayer) -> (Int, Date) {
            let cameUp = prayer.prayed.map { self.day(at: $0, in: calendar) == day } ?? false
            let isNear = (prayer.span == .today || prayer.span == .until)
                && prayer.until.map { $0 <= day.adding(Self.near, in: calendar) } == true
            return (isNear && !cameUp ? 0 : 1, prayer.prayed ?? .distantPast)
        }
        let active = prayers.enumerated().compactMap { index, person in
            person.open.flatMap { $0.isActive(on: day) ? (order: order($0), index: index, id: person.id) : nil }
        }
        return active.sorted { ($0.order.0, $0.order.1, $0.index) < ($1.order.0, $1.order.1, $1.index) }
            .prefix(Self.namesInAPause).map(\.id)
    }

    /// The person to ask about: the one whose prayer has been over the longest, if nobody was asked about it yet.
    public func personToAskAbout(on day: Day) -> PrayerFor.ID? {
        prayers.filter { $0.open?.isWaiting(on: day) == true && $0.open?.asked == nil }
            .min { ($0.open?.until ?? day) < ($1.open?.until ?? day) }?.id
    }

    /// Lets go of what is over: a name for just one day, and a prayer that someone was asked about and
    /// left. Call it before the prayers are shown.
    public mutating func tidyPrayers(on day: Day, in calendar: Calendar) {
        for index in prayers.indices {
            guard let last = prayers[index].prayers.indices.last, prayers[index].prayers[last].isOpen else { continue }
            let prayer = prayers[index].prayers[last]
            if prayer.span == .aWhile, prayer.until == nil {
                // A name from version 1 starts its four weeks now.
                prayers[index].prayers[last].last(.aWhile, until: nil, from: day, in: calendar)
            } else if prayer.isWaiting(on: day) {
                if prayer.span == .today {
                    prayers[index].prayers.remove(at: last)
                } else if let asked = prayer.asked, asked < day {
                    prayers[index].prayers[last].end(.rested, on: asked)
                }
            }
        }
        prayers.removeAll(where: \.prayers.isEmpty)
    }

    /// Adds a prayer, for someone new or for a person with this name. An open prayer changes instead.
    /// A blank name adds nothing.
    @discardableResult
    public mutating func pray(
        for name: String, ask: String = "", span: Prayer.Span = .aWhile, until: Day? = nil, on day: Day, in calendar: Calendar
    ) -> PrayerFor.ID? {
        let name = name.trimmed
        guard !name.isEmpty else { return nil }
        let id: PrayerFor.ID
        if let person = person(named: name) {
            id = person.id
        } else {
            let person = PrayerFor(name: name, prayers: [])
            prayers.append(person)
            id = person.id
        }
        changePrayer(for: id, name: name, ask: ask, span: span, until: until, on: day, in: calendar)
        return id
    }

    /// Changes the open prayer, or starts one. A blank name leaves the name as it is.
    public mutating func changePrayer(
        for id: PrayerFor.ID, name: String, ask: String, span: Prayer.Span, until: Day?, on day: Day, in calendar: Calendar
    ) {
        guard let index = prayers.firstIndex(where: { $0.id == id }) else { return }
        if !name.trimmed.isEmpty { prayers[index].name = name.trimmed }
        if prayers[index].open == nil { prayers[index].prayers.append(Prayer()) }
        edit(id) {
            $0.ask = ask.trimmed
            $0.last(span, until: until, from: day, in: calendar)
        }
    }

    /// Goes on praying. Something new to ask for starts a new prayer, and the one before comes to rest.
    public mutating func keepPraying(
        for id: PrayerFor.ID, name: String, ask: String, span: Prayer.Span, until: Day?, on day: Day, in calendar: Calendar
    ) {
        if let before = person(id)?.open?.ask, !before.isEmpty, before != ask.trimmed { rest(id, on: day) }
        changePrayer(for: id, name: name, ask: ask, span: span, until: until, on: day, in: calendar)
    }

    /// The name came up.
    public mutating func prayed(for id: PrayerFor.ID, at date: Date) { edit(id) { $0.prayed = date } }

    /// Oasis asked how this person is. It doesn't ask again.
    public mutating func askedAbout(_ id: PrayerFor.ID, on day: Day) { edit(id) { $0.asked = day } }

    public mutating func rest(_ id: PrayerFor.ID, on day: Day) { edit(id) { $0.end(.rested, on: day) } }

    /// Keeps what happened with the person and, if there are any words, in the journal.
    public mutating func answered(_ id: PrayerFor.ID, note: String, at date: Date, on day: Day) {
        guard let person = person(id), let prayer = person.open else { return }
        let note = note.trimmed
        edit(id) {
            $0.end(.answered, on: day)
            $0.note = note.isEmpty ? nil : note
        }
        // The prayer's id, so that it is the same entry on every device.
        if !note.isEmpty { save(Entry(id: prayer.id, kind: .gratitude, title: "Thankful for \(person.name)", text: note, date: date)) }
    }

    /// Changes the open prayer of a person, if there is one.
    private mutating func edit(_ id: PrayerFor.ID, _ change: (inout Prayer) -> Void) {
        guard let index = prayers.firstIndex(where: { $0.id == id }), prayers[index].open != nil else { return }
        change(&prayers[index].prayers[prayers[index].prayers.count - 1])
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
