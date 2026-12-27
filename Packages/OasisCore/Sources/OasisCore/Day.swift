import Foundation

/// A day on the person's calendar, stored as "2026-12-27" so that it stays the same day in every
/// time zone.
public struct Day: Codable, Hashable, Comparable, Sendable, CustomStringConvertible {
    public let description: String

    public init(_ date: Date, in calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        func padded(_ value: Int?, _ width: Int) -> String {
            let digits = String(value ?? 0)
            return String(repeating: "0", count: max(0, width - digits.count)) + digits
        }
        description = "\(padded(parts.year, 4))-\(padded(parts.month, 2))-\(padded(parts.day, 2))"
    }

    public init(from decoder: any Decoder) throws {
        description = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }

    /// Noon on this day.
    public func date(in calendar: Calendar) -> Date {
        let parts = description.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return .distantPast }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
            ?? .distantPast
    }

    public func adding(_ days: Int, in calendar: Calendar) -> Day {
        Day(calendar.date(byAdding: .day, value: days, to: date(in: calendar)) ?? date(in: calendar), in: calendar)
    }

    /// Counts up by one each day.
    public func number(in calendar: Calendar) -> Int {
        let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 12)) ?? .distantPast
        return calendar.dateComponents([.day], from: start, to: date(in: calendar)).day ?? 0
    }

    public static func < (a: Day, b: Day) -> Bool { a.description < b.description }
}
