import OasisCore
import SwiftUI

/// All books. A tap opens a book's chapters.
struct BookPicker: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @State private var open: String?

    var body: some View {
        SheetPage(title: "Books") {
            let split = Bible.firstOfNewTestament
            section("Old Testament", Array(Bible.books.prefix(split)))
            section("New Testament", Array(Bible.books.dropFirst(split)))
        }
    }

    private func section(_ title: String, _ books: [Book]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SmallHeading(title).padding(.bottom, 8)
            Rule()
            ForEach(books) { book in
                Button {
                    if book.chapters == 1 { return app.open(VerseRef(book.id, 1, 1)) }
                    withAnimation(.easeInOut(duration: 0.2)) { open = open == book.id ? nil : book.id }
                } label: {
                    Text(book.name)
                        .font(.display(24))
                        .underline(book.id == store.library.place.book)
                        .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(Pressed())
                .accessibilityAddTraits(book.id == store.library.place.book ? .isSelected : [])
                if open == book.id { chapters(of: book) }
                Rule()
            }
        }
    }

    private func chapters(of book: Book) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 4)], alignment: .leading, spacing: 4) {
            ForEach(1...book.chapters, id: \.self) { number in
                Button { app.open(VerseRef(book.id, number, 1)) } label: {
                    Text("\(number)").font(.plain(17)).monospacedDigit()
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .contentShape(.rect)
                }
                .buttonStyle(Pressed())
                .accessibilityLabel("\(book.chapterName) \(number)")
            }
        }
        .padding(.bottom, 10)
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
