import Foundation
import OasisCore
import Observation

/// The prayer step on the watch: a few people, one at a time. What changes goes to the iPhone.
@Observable
final class WatchPrayers {
    private(set) var round = PrayerRound(names: [])
    /// The sun sets after a name, and rises with the next one.
    private(set) var sunIsUp = true
    /// Someone who was just named, until it is clear for how long.
    var newName: String?

    @ObservationIgnored private let people: OasisStore
    @ObservationIgnored private let phone: PhoneLink
    /// The day that the pause counts for.
    @ObservationIgnored private let day: Day
    @ObservationIgnored private var hasEnded = false

    init(people: OasisStore, phone: PhoneLink, day: Day) {
        self.people = people
        self.phone = phone
        self.day = day
    }

    /// The person on the screen. None at the end, or when the iPhone ended the prayer meanwhile.
    var person: PrayerFor? {
        switch round.page {
        case .name(let id), .change(let id), .thanks(let id): people.library.person(id).flatMap { $0.open == nil ? nil : $0 }
        case .anyoneElse: nil
        }
    }

    var isCalm: Bool {
        guard newName == nil else { return false }
        return switch round.page {
        case .name, .anyoneElse: true
        case .change, .thanks: false
        }
    }

    var isLastName: Bool { round.place == round.names.count - 1 }

    func begin() {
        let library = people.library
        round = PrayerRound(names: library.names(on: day, in: people.calendar), asksAbout: library.personToAskAbout(on: day))
        if case .change(let id) = round.page { tell(library.change(id, .asked, on: day)) }
    }

    /// Lets the sun set, and goes to the next name.
    func finishName(isStill: Bool) async {
        guard case .name(let id) = round.page, sunIsUp else { return }
        tell(people.library.change(id, .cameUp, on: day))
        if !isStill {
            sunIsUp = false
            try? await Task.sleep(for: .milliseconds(700))
            // The person may have left while the sun was setting.
            if hasEnded { return }
        }
        round.next()
        sunIsUp = true
    }

    func somethingChanged() { round.somethingChanged() }
    func giveThanks() { round.giveThanks() }
    /// Goes on without a change.
    func skip() { round.next() }

    func keepPraying() {
        if let person { tell(people.library.keeping(person.id, on: day, in: people.calendar)) }
        round.keepPraying()
    }

    func letItRest() {
        if let person { tell(people.library.change(person.id, .rested, on: day)) }
        round.leave()
    }

    /// Keeps that it was answered, and what was said about it.
    func finishThanks(_ recording: (sound: URL, seconds: Int)? = nil) {
        guard case .thanks = round.page else { return }
        if let person, let prayer = person.open {
            let entry = recording.map {
                // The prayer's id, as on the iPhone, so that it is the same entry on both.
                OasisCore.Entry(
                    id: prayer.id, kind: .gratitude, title: "Thankful for \(person.name)", text: "", date: people.now,
                    recording: Recording(file: "\(UUID().uuidString).m4a", seconds: $0.seconds))
            }
            tell(people.library.change(person.id, .answered, on: day), entry: entry, sound: recording?.sound)
        }
        round.leave()
    }

    /// Someone who came to mind at the end comes up right away.
    func add(_ span: Prayer.Span) {
        guard let newName else { return }
        self.newName = nil
        guard let change = people.library.adding(newName, span: span, on: day, in: people.calendar) else { return }
        tell(change)
        if let person = people.library.prayers.first(where: { $0.open?.id == change.prayer }) { round.add(person.id) }
    }

    func end() {
        finishThanks()
        hasEnded = true
    }

    private func tell(_ change: PrayerChange?, entry: OasisCore.Entry? = nil, sound: URL? = nil) {
        guard let change else { return }
        let now = people.now
        people.change { $0.take(change, at: now) }
        people.saveNow()
        phone.handOver(entry: entry, prayer: change, sound: sound)
    }
}
