import Foundation
import OasisCore
import Observation
import UserNotifications

/// Asks for, sets and hears the daily reminders, which iOS sends even when the app isn't running.
@Observable
final class Reminders: NSObject, UNUserNotificationCenterDelegate {
    enum Permission { case unknown, allowed, denied }

    private(set) var permission = Permission.unknown
    /// The check-in whose reminder was tapped.
    var opened: TimeOfDay?

    @ObservationIgnored private let center: UNUserNotificationCenter?
    @ObservationIgnored private var scheduled: [Reminder] = []
    private static let endOfSilence = "silence.end"

    init(isDemo: Bool = false) {
        center = isDemo ? nil : .current()
        super.init()
        center?.delegate = self
    }

    func refresh() async {
        guard let center else { return }
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: permission = .unknown
        case .denied: permission = .denied
        default: permission = .allowed
        }
    }

    func ask(for checkIns: [CheckIn]) async {
        guard let center else { return }
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        await refresh()
        update(for: checkIns)
    }

    /// Sets the reminders again when a check-in changed.
    func update(for checkIns: [CheckIn]) {
        let next = Reminder.all(for: checkIns)
        guard let center, permission == .allowed, next != scheduled else { return }
        scheduled = next
        center.removePendingNotificationRequests(withIdentifiers: TimeOfDay.allCases.map { "check-in.\($0.rawValue)" })
        for reminder in next {
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default
            let time = DateComponents(hour: reminder.hour, minute: reminder.minute)
            center.add(UNNotificationRequest(
                identifier: reminder.id, content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: time, repeats: true)))
        }
    }

    #if os(iOS)
    /// Rings the bell for a silence that ends while the app is in the background. The watch has no such
    /// sounds, and stays awake instead.
    func ringBell(at end: Date, now: Date) {
        guard let center, permission == .allowed, end > now else { return }
        let content = UNMutableNotificationContent()
        content.title = "The sun is down"
        content.body = "Your quiet time is over. Take all the time you need."
        content.sound = UNNotificationSound(named: UNNotificationSoundName("bell.wav"))
        center.add(UNNotificationRequest(
            identifier: Self.endOfSilence, content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: end.timeIntervalSince(now), repeats: false)))
    }

    func cancelBell() {
        center?.removePendingNotificationRequests(withIdentifiers: [Self.endOfSilence])
        center?.removeDeliveredNotifications(withIdentifiers: [Self.endOfSilence])
    }
    #endif

    // iOS calls both of these on the main thread.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let id = response.notification.request.identifier
        MainActor.assumeIsolated {
            opened = id.split(separator: ".").last.flatMap { TimeOfDay(rawValue: String($0)) }
        }
        completionHandler()
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([])
    }
}
