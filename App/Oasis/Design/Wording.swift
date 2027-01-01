import Foundation
import OasisCore

/// Numbers in words that read well and that VoiceOver says right.
enum Wording {
    static func minutes(_ count: Int) -> String { count == 1 ? "1 minute" : "\(count) minutes" }

    /// "today", "tomorrow" or "in 3 days"
    static func day(_ day: Day, in store: OasisStore) -> String {
        let days = day.number(in: store.calendar) - store.today.number(in: store.calendar)
        return days <= 0 ? "today" : days == 1 ? "tomorrow" : "in \(days) days"
    }

    static func time(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds.rounded(.up)).formatted(.units(allowed: [.minutes, .seconds], width: .wide))
    }
}
