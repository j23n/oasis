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
                Rule(isHorizon: true)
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
    var mark: Highlight?
    var note: String?

    var body: some View {
        Button { app.open(ref) } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    if let mark { Circle().fill(mark.color).frame(width: 14, height: 14) }
                    Text(Bible.name(ref)).font(.plain(15, .medium))
                    Spacer()
                    if let note { Text(note).font(.plain(14)) }
                }
                Text(text).font(.reading(19)).lineSpacing(4).multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 13)
            .contentShape(.rect)
            .overlay(alignment: .bottom) { Rule() }
        }
        .buttonStyle(Pressed())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens it in the Bible")
    }
}

/// What someone saved, highlighted or is learning.
struct KeptVersesView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store

    var body: some View {
        let library = store.library
        SheetPage(title: "Kept verses") {
            if library.saved.isEmpty, library.highlights.isEmpty, library.learning.isEmpty {
                Explanation("Tap a verse in the Bible to save it, highlight it or learn it by heart. You’ll find it here.")
            }
            if !library.learning.isEmpty {
                section("Learning by heart") {
                    ForEach(library.learning.sorted { $0.due < $1.due }) { item in
                        VerseRow(ref: item.ref, text: text(item.ref), note: item.due <= store.today ? "Ready to practice" : nil)
                            .contextMenu {
                                Button("Practice", systemImage: "brain") { app.practice(.learn, verse: item.ref) }
                                Button("Stop learning", systemImage: "xmark") { store.change { $0.stopLearning(item.ref) } }
                            }
                            .accessibilityAction(named: "Practice") { app.practice(.learn, verse: item.ref) }
                            .accessibilityAction(named: "Stop learning") { store.change { $0.stopLearning(item.ref) } }
                    }
                }
            }
            if !library.saved.isEmpty {
                section("Saved") { ForEach(library.saved.sorted(), id: \.self) { VerseRow(ref: $0, text: text($0)) } }
            }
            if !library.highlights.isEmpty {
                section("Highlighted") {
                    ForEach(library.highlights.keys.sorted(), id: \.self) { ref in
                        VerseRow(ref: ref, text: text(ref), mark: library.highlights[ref])
                    }
                }
            }
        }
    }

    private func text(_ ref: VerseRef) -> String { Bible.text(Passage(ref)) ?? "" }

    private func section(_ title: String, @ViewBuilder _ rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SmallHeading(title).padding(.bottom, 8)
            Rule()
            LazyVStack(spacing: 0, content: rows)
        }
    }
}
