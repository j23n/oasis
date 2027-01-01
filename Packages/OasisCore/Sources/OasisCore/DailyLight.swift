import Foundation

/// A verse for each morning and evening from Daily Light on the Daily Path, a devotional from around 1875.
/// It is the one that opens the page, or a gentler one where that is heavy. docs/daily-light.md describes the file.
enum DailyLight {
    struct Entry: Sendable {
        let morning: Passage
        let evening: Passage
    }

    /// By month and day, such as "02-29".
    static let entries: [String: Entry] = {
        guard let url = Bundle.module.url(forResource: "DailyLight", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [:] }
        var entries: [String: Entry] = [:]
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "\t")
            guard parts.count == 3, let morning = passage(parts[1]), let evening = passage(parts[2]) else { continue }
            entries[String(parts[0])] = Entry(morning: morning, evening: evening)
        }
        return entries
    }()

    /// The book goes by the Gregorian year, whatever calendar the phone uses.
    static func entry(on day: Day, in calendar: Calendar) -> Entry? {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return entries[String(Day(day.date(in: calendar), in: gregorian).description.suffix(5))]
    }

    /// "PHP 3:13-14"
    private static func passage(_ text: Substring) -> Passage? {
        let parts = text.split { " :-".contains($0) }
        guard parts.count >= 3, let chapter = Int(parts[1]), let verse = Int(parts[2]) else { return nil }
        return Passage(String(parts[0]), chapter, verse, through: parts.count > 3 ? Int(parts[3]) : nil)
    }
}
