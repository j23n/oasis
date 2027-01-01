import Foundation

public struct VerseRef: Codable, Hashable, Sendable, Comparable, CustomStringConvertible {
    public let book: String
    public let chapter: Int
    public let verse: Int

    public init(_ book: String, _ chapter: Int, _ verse: Int) {
        self.book = book
        self.chapter = chapter
        self.verse = verse
    }

    /// "PSA.23.1", which is also how it is stored.
    public init?(_ text: String) {
        let parts = text.split(separator: ".")
        guard parts.count == 3, let chapter = Int(parts[1]), let verse = Int(parts[2]) else { return nil }
        self.init(String(parts[0]), chapter, verse)
    }

    public var description: String { "\(book).\(chapter).\(verse)" }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let ref = VerseRef(try container.decode(String.self)) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "not a verse")
        }
        self = ref
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }

    public static func < (a: VerseRef, b: VerseRef) -> Bool {
        let order = Bible.order
        return (order[a.book] ?? .max, a.chapter, a.verse) < (order[b.book] ?? .max, b.chapter, b.verse)
    }
}

/// Verses that follow each other in one chapter.
public struct Passage: Codable, Hashable, Sendable {
    public let first: VerseRef
    public let count: Int

    public init(_ book: String, _ chapter: Int, _ verse: Int, through last: Int? = nil) {
        first = VerseRef(book, chapter, verse)
        count = max(1, (last ?? verse) - verse + 1)
    }

    public init(_ verse: VerseRef) {
        first = verse
        count = 1
    }

    public var verses: [VerseRef] {
        (0..<count).map { VerseRef(first.book, first.chapter, first.verse + $0) }
    }
}

public struct Verse: Equatable, Sendable, Identifiable {
    public let number: Int
    /// Lines of poetry are separated by a line feed. A tab starts an indented one.
    public let text: String
    public let startsParagraph: Bool
    /// The part of a verse that follows a heading.
    public let continues: Bool

    public var id: String { continues ? "\(number)+" : "\(number)" }

    /// The text on one line.
    public var plain: String {
        text.replacingOccurrences(of: "\n\t", with: " ").replacingOccurrences(of: "\n", with: " ")
    }
}

public struct Chapter: Equatable, Sendable {
    public enum Block: Equatable, Sendable {
        case heading(String)
        /// The title a psalm came with, such as "A Psalm of David."
        case title(String)
        case verse(Verse)
    }

    public let number: Int
    public let blocks: [Block]

    public var verses: [Verse] {
        blocks.compactMap { if case .verse(let verse) = $0 { verse } else { nil } }
    }

    /// A verse's whole text on one line.
    public func text(of number: Int) -> String? {
        let parts = verses.filter { $0.number == number }
        return parts.isEmpty ? nil : parts.map(\.plain).joined(separator: " ")
    }
}

public struct Book: Hashable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let chapters: Int

    /// "Psalm" for one psalm, and the book's name otherwise.
    public var chapterName: String { id == "PSA" ? "Psalm" : name }
}

/// The Berean Standard Bible, read from the files in the package. docs/bible.md describes them.
public enum Bible {
    public static let translation = "Berean Standard Bible"
    public static let books: [Book] = {
        (read("books") ?? "").split(separator: "\n").compactMap { line in
            let parts = line.split(separator: "\t")
            guard parts.count == 3, let chapters = Int(parts[2]) else { return nil }
            return Book(id: String(parts[0]), name: String(parts[1]), chapters: chapters)
        }
    }()
    static let order = Dictionary(uniqueKeysWithValues: books.enumerated().map { ($0.element.id, $0.offset) })
    public static var firstOfNewTestament: Int { order["MAT"] ?? 39 }

    public static func book(_ id: String) -> Book? { order[id].map { books[$0] } }

    static func read(_ name: String) -> String? {
        guard let url = Bundle.module.url(forResource: name, withExtension: "txt", subdirectory: "Bible") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    public static func chapters(of book: String) -> [Chapter] {
        guard let text = read(book) else { return [] }
        var chapters: [Chapter] = [], blocks: [Chapter.Block] = [], number = 0
        func close() {
            if number > 0 { chapters.append(Chapter(number: number, blocks: blocks)) }
            blocks = []
        }
        for line in text.split(separator: "\n") {
            switch line.first {
            case "#":
                close()
                number = Int(line.dropFirst()) ?? 0
            case "=": blocks.append(.heading(String(line.dropFirst())))
            case "~": blocks.append(.title(String(line.dropFirst())))
            default:
                let digits = line.prefix { $0.isASCII && $0.isNumber }
                guard let verse = Int(digits), let mark = line.dropFirst(digits.count).first else { continue }
                blocks.append(.verse(Verse(
                    number: verse,
                    text: line.dropFirst(digits.count + 1).replacingOccurrences(of: "⏎", with: "\n"),
                    startsParagraph: mark == "¶", continues: mark == "+")))
            }
        }
        close()
        return chapters
    }

    public static func chapter(_ book: String, _ number: Int) -> Chapter? {
        chapters(of: book).first { $0.number == number }
    }

    /// "Psalm 23:1–3"
    public static func name(_ passage: Passage) -> String {
        "\(book(passage.first.book)?.chapterName ?? passage.first.book) \(range(passage))"
    }

    /// "23:1–3"
    public static func range(_ passage: Passage) -> String {
        let first = passage.first
        let end = passage.count > 1 ? "–\(first.verse + passage.count - 1)" : ""
        return "\(first.chapter):\(first.verse)\(end)"
    }

    public static func name(_ verse: VerseRef) -> String { name(Passage(verse)) }

    /// The passage on its own. Quotation marks whose partner is in another verse are left out.
    public static func text(_ passage: Passage) -> String? {
        guard let chapter = chapter(passage.first.book, passage.first.chapter) else { return nil }
        let parts = passage.verses.compactMap { chapter.text(of: $0.verse) }
        return parts.isEmpty ? nil : pairedQuotes(parts.joined(separator: " "))
    }

    /// The text without the quotation marks that open or close a speech going on outside it.
    static func pairedQuotes(_ text: String) -> String {
        let characters = Array(text)
        var double: [Int] = [], single: [Int] = [], unpaired: Set<Int> = []
        var index = 0
        while index < characters.count {
            switch characters[index] {
            case "“": double.append(index)
            case "‘": single.append(index)
            case "”": if double.popLast() == nil { unpaired.insert(index) }
            case "’":
                let next = index + 1 < characters.count ? characters[index + 1] : " "
                let followsLetter = index > 0 && characters[index - 1].isLetter
                if followsLetter, next.isLetter || single.isEmpty { break } // an apostrophe
                if single.popLast() != nil { break }
                if next == "’" { // The text has a few of these for ”.
                    if double.popLast() == nil { unpaired.formUnion([index, index + 1]) }
                    index += 1
                } else {
                    unpaired.insert(index)
                }
            default: break
            }
            index += 1
        }
        unpaired.formUnion(double + single)
        guard !unpaired.isEmpty else { return text }
        return String(characters.indices.filter { !unpaired.contains($0) }.map { characters[$0] })
            .trimmingCharacters(in: .whitespaces)
    }
}
