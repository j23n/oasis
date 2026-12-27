import Foundation

/// Every verse, ready to be searched. Making it reads the whole Bible, so do it away from the main
/// actor and keep it.
public struct BibleSearch: Sendable {
    public struct Hit: Hashable, Sendable, Identifiable {
        public let ref: VerseRef
        public let text: String
        public var id: VerseRef { ref }
    }

    private let verses: [(hit: Hit, folded: String)]

    public init() {
        var verses: [(Hit, String)] = []
        verses.reserveCapacity(31_100)
        for book in Bible.books {
            for chapter in Bible.chapters(of: book.id) {
                var seen: Int?
                for verse in chapter.verses {
                    defer { seen = verse.number }
                    let ref = VerseRef(book.id, chapter.number, verse.number)
                    if seen == verse.number, let last = verses.popLast() {
                        let text = last.0.text + " " + verse.plain
                        verses.append((Hit(ref: ref, text: text), Self.fold(text)))
                    } else {
                        verses.append((Hit(ref: ref, text: verse.plain), Self.fold(verse.plain)))
                    }
                }
            }
        }
        self.verses = verses.map { (hit: $0.0, folded: $0.1) }
    }

    public var count: Int { verses.count }

    static func fold(_ text: String) -> String {
        text.replacingOccurrences(of: "’", with: "'").lowercased()
    }

    /// The verses that hold every word, the ones with the whole phrase first.
    public func find(_ query: String, limit: Int = 100) -> [Hit] {
        let phrase = Self.fold(query).trimmingCharacters(in: .whitespacesAndNewlines)
        let words = phrase.split(whereSeparator: \.isWhitespace).map(String.init)
        guard phrase.count > 1 else { return [] }
        var whole: [Hit] = [], parts: [Hit] = []
        for (hit, folded) in verses {
            if folded.contains(phrase) {
                whole.append(hit)
                if whole.count == limit { break }
            } else if words.count > 1, parts.count < limit, words.allSatisfy(folded.contains) {
                parts.append(hit)
            }
        }
        return Array((whole + parts).prefix(limit))
    }

    /// The place a query names, such as "Psalm 23", "john 3:16" or "1 cor 13".
    public static func place(_ query: String) -> VerseRef? {
        let text = fold(query).trimmingCharacters(in: .whitespaces)
        guard let match = text.wholeMatch(of: /((?:[123] ?)?[a-z][a-z ]*?)\.? *(\d+)(?:[:.](\d+))?/),
              let chapter = Int(match.2) else { return nil }
        let name = match.1.replacingOccurrences(of: " ", with: "")
        let matching = Bible.books.filter {
            $0.name.lowercased().replacingOccurrences(of: " ", with: "").hasPrefix(name) || $0.id.lowercased() == name
        }
        guard name.filter(\.isLetter).count > 1, let book = matching.first(where: { $0.id.lowercased() == name }) ?? matching.first,
              (1...book.chapters).contains(chapter) else { return nil }
        return VerseRef(book.id, chapter, match.3.flatMap { Int($0) } ?? 1)
    }
}
