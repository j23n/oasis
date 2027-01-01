import Foundation
import HealthKit
import OasisCore
import os

/// Saves mindful minutes and moods from the watch, if the person turned that on in the iPhone app.
/// Health itself keeps both devices alike, so the iPhone doesn't save them again.
final class WatchHealth {
    private let health: HKHealthStore?
    private let log = Logger(subsystem: "com.j23n.oasis", category: "health")

    init(isDemo: Bool = false) { health = !isDemo && HKHealthStore.isHealthDataAvailable() ? HKHealthStore() : nil }

    /// One entry for a whole session.
    func save(_ session: DateInterval) async {
        await save(HKCategorySample(
            type: HKCategoryType(.mindfulSession), value: HKCategoryValue.notApplicable.rawValue,
            start: session.start, end: session.end))
    }

    func save(_ mood: Mood, at date: Date) async {
        await save(HKStateOfMind(date: date, kind: .momentaryEmotion, valence: mood.valence, labels: [], associations: []))
    }

    /// The system asks for permission the first time only, and both calls come after a finished pause.
    private func save(_ sample: HKSample) async {
        guard let health else { return }
        do {
            try await health.requestAuthorization(toShare: [sample.sampleType], read: [])
            try await health.save(sample)
        } catch {
            log.error("Health didn't save it.")
        }
    }
}
