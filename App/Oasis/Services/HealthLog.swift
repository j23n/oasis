import Foundation
import HealthKit
import OasisCore
import Observation
import os

/// Apple Health, both ways, and each only if the person wants it: the time of a pause and a mood go
/// there, and what happened today comes from there, to write about in the journal.
@Observable
final class HealthLog {
    /// What Oasis saves.
    enum Saving: String, CaseIterable, Identifiable {
        case minutes = "savesMindfulMinutes", moods = "savesMoods"
        var id: Self { self }
    }

    private static let reads = "readsFromHealth"

    private(set) var saving: Set<Saving>
    /// What the journal may read. iOS never says if the person refused it there: it looks like a day
    /// without anything.
    private(set) var reading: Set<DayFact.Kind>
    /// Health's own switch for saving is off, which only the person can change, in the Health app.
    private(set) var denied: Set<Saving> = []
    /// Today, as far as the journal has asked. It isn't kept.
    private(set) var facts: [DayFact] = []

    /// Where the day begins that the journal looks at.
    @ObservationIgnored var startOfToday: () -> Date = { Calendar.current.startOfDay(for: .now) }

    let isAvailable: Bool
    @ObservationIgnored private let health: HKHealthStore?
    @ObservationIgnored private let settings: UserDefaults
    @ObservationIgnored private let isDemo: Bool
    @ObservationIgnored private let log = Logger(subsystem: "com.j23n.oasis", category: "health")

    init(settings: UserDefaults, isDemo: Bool = false, demo: [DayFact] = []) {
        self.settings = settings
        self.isDemo = isDemo
        isAvailable = isDemo || HKHealthStore.isHealthDataAvailable()
        health = isAvailable && !isDemo ? HKHealthStore() : nil
        saving = Set(Saving.allCases.filter { settings.bool(forKey: $0.rawValue) })
        reading = Set((settings.stringArray(forKey: Self.reads) ?? []).compactMap(DayFact.Kind.init))
        facts = demo
        refresh()
    }

    func isSaving(_ item: Saving) -> Bool { saving.contains(item) }

    func refresh() {
        denied = saving.filter { health?.authorizationStatus(for: sampleType($0)) == .sharingDenied }
    }

    private func sampleType(_ item: Saving) -> HKSampleType {
        switch item {
        case .minutes: HKCategoryType(.mindfulSession)
        case .moods: HKObjectType.stateOfMindType()
        }
    }

    private func sampleType(_ kind: DayFact.Kind) -> HKSampleType {
        switch kind {
        case .movement: HKObjectType.workoutType()
        case .daylight: HKQuantityType(.timeInDaylight)
        case .sleep: HKCategoryType(.sleepAnalysis)
        case .mood: HKObjectType.stateOfMindType()
        case .mindful: HKCategoryType(.mindfulSession)
        }
    }

    // MARK: Permission

    func set(_ item: Saving, _ isOn: Bool) async {
        if isOn { saving.insert(item) } else { saving.remove(item) }
        settings.set(isOn, forKey: item.rawValue)
        if isOn { await ask() }
        refresh()
    }

    func set(_ kinds: Set<DayFact.Kind>) async {
        let isMore = !kinds.isSubset(of: reading)
        reading = kinds
        settings.set(kinds.map(\.rawValue).sorted(), forKey: Self.reads)
        if isMore { await ask() }
        await look()
    }

    /// iOS asks for each type the first time only.
    private func ask() async {
        do {
            try await health?.requestAuthorization(
                toShare: Set(saving.map { sampleType($0) }), read: Set(reading.map { sampleType($0) }))
        } catch {
            log.error("Health didn't ask for permission.")
        }
    }

    // MARK: Saving

    /// One entry for a whole session.
    func save(_ session: DateInterval) async {
        guard isSaving(.minutes) else { return }
        await save("Mindful minutes", [HKCategorySample(
            type: HKCategoryType(.mindfulSession), value: HKCategoryValue.notApplicable.rawValue,
            start: session.start, end: session.end)])
    }

    func save(_ mood: Mood, at date: Date) async {
        guard isSaving(.moods) else { return }
        await save("Moods", [HKStateOfMind(
            date: date, kind: .momentaryEmotion, valence: mood.valence, labels: mood.words.map(\.label),
            associations: mood.causes.map(\.association))])
    }

    private func save(_ name: String, _ samples: [HKSample]) async {
        guard let health else { return }
        do {
            try await health.save(samples)
            log.info("\(name, privacy: .public) are saved.")
        } catch {
            log.error("\(name, privacy: .public) can't be saved.")
            refresh()
        }
    }

    // MARK: Reading

    /// Looks at today, for the journal. What the app itself saved is left out.
    func look(now: Date = .now, calendar: Calendar = .current) async {
        guard !isDemo else { return }
        guard let health, !reading.isEmpty else { return facts = [] }
        let today = startOfToday(), evening = calendar.startOfDay(for: today).addingTimeInterval(-6 * 3600)
        let day = HKQuery.predicateForSamples(withStart: today, end: now, options: .strictStartDate)
        let night = HKQuery.predicateForSamples(withStart: evening, end: now, options: .strictStartDate)
        let others = NSCompoundPredicate(andPredicateWithSubpredicates: [
            day, NSCompoundPredicate(notPredicateWithSubpredicate: HKQuery.predicateForObjects(from: HKSource.default())),
        ])
        func time(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }

        var found: [DayFact?] = []
        if reading.contains(.movement) {
            let workouts = await samples(.workout(day), in: health)
            found += workouts.suffix(3).map {
                .movement($0.workoutActivityType.word, minutes: Int(($0.duration / 60).rounded()), at: time($0.startDate))
            }
        }
        if reading.contains(.daylight) {
            let query = HKStatisticsQueryDescriptor(
                predicate: .quantitySample(type: HKQuantityType(.timeInDaylight), predicate: day), options: .cumulativeSum)
            let sum = try? await query.result(for: health)?.sumQuantity()
            found.append(.daylight(minutes: Int((sum?.doubleValue(for: .minute()) ?? 0).rounded())))
        }
        if reading.contains(.sleep) {
            let asleep = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
            let nights = await samples(.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: night), in: health)
            found.append(.sleep(minutes: DayFact.minutes(of: nights.filter { asleep.contains($0.value) }.map(\.stretch))))
        }
        if reading.contains(.mood), let mood = await samples(.stateOfMind(others), in: health).last {
            found.append(.mood(Mood(valence: mood.valence), at: time(mood.startDate)))
        }
        if reading.contains(.mindful) {
            let quiet = await samples(.categorySample(type: HKCategoryType(.mindfulSession), predicate: others), in: health)
            found.append(.mindful(minutes: DayFact.minutes(of: quiet.map(\.stretch))))
        }
        facts = found.compactMap(\.self)
    }

    /// Oldest first. Without permission there are none.
    private func samples<Sample: HKSample>(_ predicate: HKSamplePredicate<Sample>, in health: HKHealthStore) async -> [Sample] {
        let query = HKSampleQueryDescriptor(predicates: [predicate], sortDescriptors: [SortDescriptor(\.startDate)])
        do {
            return try await query.result(for: health)
        } catch {
            log.info("Health had nothing to read.")
            return []
        }
    }
}

private extension HKSample {
    var stretch: DateInterval { DateInterval(start: startDate, end: max(startDate, endDate)) }
}

private extension HKWorkoutActivityType {
    /// What it is called after "38 minute".
    var word: String {
        switch self {
        case .walking: "walk"
        case .running: "run"
        case .cycling: "ride"
        case .hiking: "hike"
        case .swimming: "swim"
        case .yoga: "yoga session"
        default: "workout"
        }
    }
}

private extension Feeling {
    var label: HKStateOfMind.Label {
        switch self {
        case .grateful: .grateful
        case .peaceful: .peaceful
        case .hopeful: .hopeful
        case .joyful: .joyful
        case .calm: .calm
        case .content: .content
        case .relieved: .relieved
        case .proud: .proud
        case .happy: .happy
        case .brave: .brave
        case .indifferent: .indifferent
        case .drained: .drained
        case .sad: .sad
        case .anxious: .anxious
        case .overwhelmed: .overwhelmed
        case .lonely: .lonely
        case .angry: .angry
        case .worried: .worried
        case .discouraged: .discouraged
        case .stressed: .stressed
        }
    }
}

private extension Cause {
    var association: HKStateOfMind.Association {
        switch self {
        case .spirituality: .spirituality
        case .family: .family
        case .friends: .friends
        case .partner: .partner
        case .work: .work
        case .health: .health
        case .selfCare: .selfCare
        case .community: .community
        case .tasks: .tasks
        case .weather: .weather
        case .money: .money
        case .currentEvents: .currentEvents
        }
    }
}
