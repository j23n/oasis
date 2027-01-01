import OasisCore
import SwiftUI

/// The books, open at the one that is being read. A tap opens a book's chapters.
struct BookPicker: View {
    private enum Testament: String, CaseIterable, Identifiable {
        case old = "Old Testament", new = "New Testament"
        var id: Self { self }

        init(_ book: Book) { self = Bible.books.dropFirst(Bible.firstOfNewTestament).contains(book) ? .new : .old }
    }

    @Environment(\.dismiss) private var dismiss
    let books: [Book]
    let place: VerseRef
    /// Goes back to the page before, instead of closing the sheet.
    let back: (() -> Void)?
    let choose: (VerseRef) -> Void
    @State private var testament: Testament
    @State private var open = Demo.openBook

    init(books: [Book] = Bible.books, place: VerseRef, back: (() -> Void)? = nil, choose: @escaping (VerseRef) -> Void) {
        self.books = books
        self.place = place
        self.back = back
        self.choose = choose
        _testament = State(initialValue: Bible.book(place.book).map(Testament.init) ?? .old)
    }

    var body: some View {
        Group {
            if let open { chapters(of: open) } else { list }
        }
        .animation(.easeInOut(duration: 0.2), value: open)
    }

    // MARK: The books

    private var list: some View {
        VStack(alignment: .leading, spacing: 14) {
            SheetHeading(title: "Books", back: back) { dismiss() }
            // The plan's own list of books leads back to the plan already.
            if back == nil { NextReadingRow() }
            if Set(books.map { Testament($0) }).count > 1 {
                Segments(label: "Part of the Bible", values: Testament.allCases, title: \.rawValue, choice: $testament)
            }
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(spacing: 0) { ForEach(books.filter { Testament($0) == testament }, content: row) }
                        .padding(.bottom, 40)
                }
                .onAppear { scroll.scrollTo(place.book, anchor: .center) }
            }
            .id(testament)
        }
        .padding(.horizontal, Theme.margin)
        .padding(.top, 24)
    }

    private func row(_ book: Book) -> some View {
        let isHere = book.id == place.book
        return Button {
            if book.chapters == 1 { choose(VerseRef(book.id, 1, 1)) } else { open = book }
        } label: {
            HStack(spacing: 10) {
                Text(book.name).font(.display(24))
                Spacer(minLength: 8)
                if isHere { Text("You’re in \(place.chapter)").font(.plain(14, .semibold)).foregroundStyle(Color.sageDeep) }
                if book.chapters > 1 {
                    Image(systemName: "chevron.right").font(.system(size: 14, weight: .medium)).foregroundStyle(Color.soft)
                }
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .background { if isHere { RoundedRectangle(cornerRadius: 16).fill(Color.tint) } }
            .overlay(alignment: .bottom) { if !isHere { Rule() } }
            .contentShape(.rect)
        }
        .buttonStyle(Pressed())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isHere ? [.isButton, .isSelected] : .isButton)
        .id(book.id)
    }

    // MARK: The chapters

    private func chapters(of book: Book) -> some View {
        let here = book.id == place.book ? place.chapter : nil
        let count = "\(book.chapters) \(book.id == "PSA" ? "psalms" : "chapters")."
        return VStack(alignment: .leading, spacing: 14) {
            SheetHeading(title: book.name, backTitle: "Books", back: { open = nil }) { dismiss() }
            Text(count + (here.map { " You’re in \(book.chapterName) \($0)." } ?? ""))
                .font(.plain(16)).foregroundStyle(Color.soft).padding(.horizontal, 6)
            ScrollViewReader { scroll in
                ScrollView {
                    ChapterGrid(chapters: Array(1...book.chapters), name: book.chapterName) { $0 == here ? .filled : .plain } choose: {
                        choose(VerseRef(book.id, $0, 1))
                    }
                    .padding(.bottom, 40)
                }
                .onAppear { if let here { scroll.scrollTo(ChapterGrid.id(here), anchor: .center) } }
            }
        }
        .padding(.horizontal, Theme.margin)
        .padding(.top, 24)
    }
}

/// The chapters of a book, to tap.
struct ChapterGrid: View {
    enum Look { case plain, tinted, outlined, filled }

    let chapters: [Int]
    let name: String
    let look: (Int) -> Look
    let choose: (Int) -> Void

    /// What a scroll view finds a chapter by.
    static func id(_ chapter: Int) -> String { "chapter.\(chapter)" }

    var body: some View {
        VStack(spacing: 8) {
            ForEach(Array(stride(from: 0, to: chapters.count, by: 6)), id: \.self) { start in
                HStack(spacing: 8) {
                    ForEach(start..<start + 6, id: \.self) { index in
                        if index < chapters.count { button(chapters[index]) } else { Color.clear.frame(height: 1).frame(maxWidth: .infinity) }
                    }
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func button(_ number: Int) -> some View {
        let look = look(number)
        return Button { choose(number) } label: {
            Text("\(number)").font(.plain(17, look == .plain ? .regular : .semibold)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.6)
                .foregroundStyle(look == .filled ? Color.white : .forest)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(look == .filled ? Color.sageDeep : look == .tinted ? .tint : .white, in: .rect(cornerRadius: 14))
                .overlay { if look == .outlined { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.sageDeep, lineWidth: 2) } }
                .contentShape(.rect)
        }
        .buttonStyle(Pressed())
        .accessibilityLabel("\(name) \(number)")
        .accessibilityAddTraits(look == .filled || look == .outlined ? .isSelected : [])
        .id(Self.id(number))
    }
}

struct SearchView: View {
    @Environment(AppModel.self) private var app
    @Environment(BibleReader.self) private var reader
    @State private var query = ""
    @State private var hits: [BibleSearch.Hit]?
    @FocusState private var isFocused: Bool

    init(query: String = "") { _query = State(initialValue: query) }

    var body: some View {
        SheetPage(title: "Search") {
            VStack(alignment: .leading, spacing: 4) {
                TextField("Words, or a place such as John 3:16", text: $query)
                    .font(.reading(22))
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .focused($isFocused)
                    .frame(minHeight: 48)
                Rule()
            }
            LazyVStack(alignment: .leading, spacing: 0) {
                if let place = BibleSearch.place(query) {
                    VerseRow(ref: place, text: Bible.text(Passage(place)) ?? "")
                }
                ForEach(hits ?? []) { VerseRow(ref: $0.ref, text: $0.text) }
                if let hits, hits.isEmpty, BibleSearch.place(query) == nil {
                    Explanation("No verse has these words. Try fewer or other ones.")
                } else if hits?.count == 100 {
                    Text("These are the first 100. More words find fewer verses.").font(.plain(15)).padding(.top, 14)
                }
            }
        }
        .onAppear { isFocused = query.isEmpty }
        .task(id: query) {
            guard query.count > 1 else { return hits = nil }
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            let found = await reader.find(query)
            if !Task.isCancelled { hits = found }
        }
    }
}

/// A verse in a list, which opens it in the Bible.
struct VerseRow: View {
    @Environment(AppModel.self) private var app
    let ref: VerseRef
    let text: String
    var mark: BookmarkColor?
    var lines: Int?
    var hasRule = true

    var body: some View {
        Button { app.open(ref) } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    if let mark { Circle().fill(mark.color).frame(width: 14, height: 14) }
                    Text(Bible.name(ref)).font(.plain(15, .medium))
                    Spacer()
                }
                Text(text).font(.reading(19)).lineSpacing(4).lineLimit(lines).multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 13)
            .contentShape(.rect)
            .overlay(alignment: .bottom) { if hasRule { Rule() } }
        }
        .buttonStyle(Pressed())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens it in the Bible")
    }
}

/// Every bookmark. Each one can be learned by heart.
struct BookmarksView: View {
    private enum Filter: Hashable { case all, learning, color(BookmarkColor) }

    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @State private var chosen = Filter.all

    private var library: Library { store.library }

    var body: some View {
        SheetPage(title: "Bookmarks") {
            if library.bookmarks.isEmpty {
                Explanation("Tap a verse in the Bible to bookmark it. You’ll find it here, and can learn it by heart.")
            } else {
                filters
                LazyVStack(spacing: 0) {
                    Rule()
                    ForEach(verses(filter), id: \.self, content: row)
                }
            }
        }
    }

    /// All of them, when the last one of a filter is gone.
    private var filter: Filter { verses(chosen).isEmpty ? .all : chosen }

    /// The next to practice come first, then the others as they are in the Bible.
    private func verses(_ filter: Filter) -> [VerseRef] {
        let learning = library.learning.sorted { ($0.due, $0.ref) < ($1.due, $1.ref) }.map(\.ref)
        let all = learning + library.bookmarks.keys.filter { !learning.contains($0) }.sorted()
        return switch filter {
        case .all: all
        case .learning: learning
        case .color(let color): all.filter { library.bookmarks[$0] == color }
        }
    }

    private var filters: some View {
        Flow(spacing: 8, lineSpacing: 8) {
            Pill(title: "All \(library.bookmarks.count)", isOn: filter == .all) { chosen = .all }
            if !library.learning.isEmpty {
                Pill(title: "Learning \(library.learning.count)", isOn: filter == .learning) { chosen = .learning }
            }
            ForEach(BookmarkColor.allCases.filter { !verses(.color($0)).isEmpty }) { color in
                let isOn = filter == .color(color)
                Button { chosen = isOn ? .all : .color(color) } label: {
                    Circle().fill(color.color).frame(width: 24, height: 24)
                        .padding(3)
                        .overlay { if isOn { Circle().strokeBorder(Color.ink, lineWidth: 1.5) } }
                        .frame(width: Theme.touch, height: Theme.touch)
                        .contentShape(.rect)
                }
                .buttonStyle(Pressed())
                .accessibilityLabel(color.title)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Show")
    }

    private func row(_ verse: VerseRef) -> some View {
        let item = library.learning.first { $0.ref == verse }
        return HStack(spacing: 10) {
            VerseRow(ref: verse, text: Bible.text(Passage(verse)) ?? "", mark: library.bookmarks[verse], lines: 2, hasRule: false)
            if let item {
                Button { app.memorize(verse) } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "circle.circle").font(.system(size: 14))
                        Text(Wording.day(item.due, in: store).capitalizedFirst).font(.plain(14, .semibold))
                    }
                    .foregroundStyle(Color.sageDeep)
                    .frame(minWidth: Theme.touch, minHeight: Theme.touch)
                    .contentShape(.rect)
                }
                .buttonStyle(Pressed())
                .accessibilityLabel("Practice \(Bible.name(verse)), next \(Wording.day(item.due, in: store))")
            } else {
                Button { learn(verse) } label: {
                    Text("Learn").font(.plain(15, .semibold)).foregroundStyle(Color.forest)
                        .padding(.horizontal, 16)
                        .frame(minHeight: Theme.touch)
                        .background(Color.tint, in: Capsule(style: .circular))
                        .contentShape(.capsule)
                }
                .buttonStyle(Pressed())
                .accessibilityLabel("Learn \(Bible.name(verse)) by heart")
            }
        }
        .overlay(alignment: .bottom) { Rule() }
        .contentShape(.rect)
        .contextMenu {
            if item != nil { Button("Stop learning", systemImage: "xmark") { store.change { $0.stopLearning(verse) } } }
            Button("Remove bookmark", systemImage: "bookmark.slash", role: .destructive) { store.change { $0.removeBookmark(verse) } }
        }
    }

    private func learn(_ verse: VerseRef) {
        let today = store.today
        withAnimation(.easeInOut(duration: 0.2)) { store.change { $0.learn(verse, today: today) } }
    }
}

extension String {
    fileprivate var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
