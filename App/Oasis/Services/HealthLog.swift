import Foundation
import HealthKit
import Observation
import os

/// Adds the time of a check-in to Apple Health as mindful minutes. The app only writes there and
/// never reads anything.
@Observable
final class HealthLog {
    private static let key = "savesMindfulMinutes"

    /// The person turned it on. Health has its own switch as well.
    private(set) var isOn: Bool
    /// Health's own switch is off, which only the person can change, in the Health app.
    private(set) var isDenied = false

    let isAvailable: Bool
    @ObservationIgnored private let health: HKHealthStore?
    @ObservationIgnored private let settings: UserDefaults
    @ObservationIgnored private let type = HKCategoryType(.mindfulSession)
    @ObservationIgnored private let log = Logger(subsystem: "com.j23n.oasis", category: "health")

    init(settings: UserDefaults, isDemo: Bool = false) {
        self.settings = settings
        isAvailable = isDemo || HKHealthStore.isHealthDataAvailable()
        health = isAvailable && !isDemo ? HKHealthStore() : nil
        isOn = isDemo || settings.bool(forKey: Self.key)
        refresh()
    }

    func refresh() { isDenied = isOn && health?.authorizationStatus(for: type) == .sharingDenied }

    /// iOS asks the first time only.
    func turnOn() async {
        set(true)
        do {
            try await health?.requestAuthorization(toShare: [type], read: [])
        } catch {
            set(false)
            log.error("Health didn't ask for permission.")
        }
        refresh()
    }

    func turnOff() {
        set(false)
        isDenied = false
    }

    private func set(_ value: Bool) {
        isOn = value
        settings.set(value, forKey: Self.key)
    }

    func save(_ stretches: [DateInterval]) async {
        guard isOn, let health, !stretches.isEmpty else { return }
        let samples = stretches.map {
            HKCategorySample(type: type, value: HKCategoryValue.notApplicable.rawValue, start: $0.start, end: $0.end)
        }
        do {
            try await health.save(samples)
            log.info("Mindful minutes are saved.")
        } catch {
            log.error("Mindful minutes can't be saved.")
            refresh()
        }
    }
}
