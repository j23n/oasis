import OasisCore
import SwiftUI

struct BibleView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @Environment(BibleReader.self) private var reader
    @State private var picked = Demo.picked

    private var place: VerseRef { store.library.place }
    private var chapter: Chapter? {
        reader.book?.id == place.book ? reader.chapters.first { $0.number == place.chapter } : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            bar
            NextReadingRow().padding(.horizontal, Theme.margin).padding(.bottom, 12)
            if let chapter {
                ChapterView(chapter: chapter, place: place, picked: $picked, target: app.target, go: go)
                    .id("\(place.book).\(place.chapter)")
            } else {
                Color.clear
            }
            if let picked {
                VerseActions(verse: picked) { self.picked = nil }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: picked)
        .task(id: place.book) { await reader.open(place.book) }
        .onChange(of: app.target, initial: true) { _, target in
            guard let target else { return }
            picked = nil
            store.change { $0.place = target }
            Task { // After the chapter has scrolled there.
                try? await Task.sleep(for: .milliseconds(600))
                if app.target == target { app.target = nil }
            }
        }
    }

    private func go(_ book: String, _ chapter: Int) {
        picked = nil
        store.change { $0.place = VerseRef(book, chapter, 1) }
    }

    private var bar: some View {
        HStack(spacing: 0) {
            Button { app.sheet = .books } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(Bible.book(place.book)?.chapterName ?? place.book) \(place.chapter)")
                        .font(.display(34)).tracking(-0.5).lineLimit(1).minimumScaleFactor(0.5)
                    Image(systemName: "chevron.down").font(.system(size: 15, weight: .medium))
                }
                .foregroundStyle(Color.forest)
                .frame(minHeight: Theme.touch)
                .contentShape(.rect)
            }
            .buttonStyle(Pressed())
            .accessibilityHint("Chooses a book and a chapter")
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Group {
                Button { store.change { $0.bibleTextSize = ($0.bibleTextSize + 1) % 3 } } label: {
                    Text("Aa").font(.display(21)).frame(width: Theme.touch, height: Theme.touch).contentShape(.rect)
                }
                .buttonStyle(Pressed())
                .accessibilityLabel("Text size")
                .accessibilityValue("\(store.library.bibleTextSize + 1) of 3")
                IconButton(icon: "bookmark", label: "Bookmarks") { app.sheet = .bookmarks }
            }
            .foregroundStyle(Color.soft)
            RoundButton(icon: "magnifyingglass", label: "Search the Bible") { app.sheet = .search }.padding(.leading, 4)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.leading, 22)
        .padding(.trailing, Theme.margin)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }
}

/// One chapter, a verse at a time.
private struct ChapterView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    let chapter: Chapter
    let place: VerseRef
    @Binding var picked: VerseRef?
    let target: VerseRef?
    let go: (String, Int) -> Void

    private var size: CGFloat { store.library.bibleFontSize }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(chapter.blocks.enumerated()), id: \.offset) { _, block in
                        switch block {
                        case .heading(let text):
                            Text(text).font(.plain(15, .semibold)).foregroundStyle(Color.forest).padding(.top, 14).padding(.bottom, 4).padding(.trailing, 12)
                                .accessibilityAddTraits(.isHeader)
                        case .title(let text):
                            Text(text).font(.plain(15)).foregroundStyle(Color.soft).padding(.bottom, 6).padding(.trailing, 12)
                        case .verse(let verse):
                            row(verse).id(verse.id)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 18)
                .padding(.trailing, 12)
                .padding(.vertical, 12)
                .card()
                .padding(.horizontal, Theme.margin)
                around
                bookmarks
                Text("\(Bible.translation), offline").font(.plain(14)).foregroundStyle(Color.soft).padding(.vertical, 16)
            }
            .onAppear { if place.verse > 1 { scroll.scrollTo("\(place.verse)", anchor: .center) } }
            .onChange(of: target) { _, target in
                if let target { withAnimation { scroll.scrollTo("\(target.verse)", anchor: .center) } }
            }
        }
    }

    private func row(_ verse: Verse) -> some View {
        let ref = VerseRef(place.book, chapter.number, verse.number), isPicked = picked == ref
        let color = store.library.bookmarks[ref]
        let isLearning = store.library.learning.contains { $0.ref == ref }
        let state = [color.map { "Bookmarked, \($0.title)" }, isLearning ? "Learning by heart" : nil].compactMap(\.self)
        return Button { picked = isPicked ? nil : ref } label: {
            HStack(alignment: .top, spacing: 6) {
                VerseText(verse: verse, size: size, mark: color, isPicked: isPicked)
                Image(systemName: "circle.circle").font(.system(size: 14)).foregroundStyle(Color.sageDeep)
                    .opacity(isLearning && !verse.continues ? 1 : 0)
                    .padding(.top, 5)
            }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: Theme.touch, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Verse \(verse.number). \(verse.plain)")
        .accessibilityValue(state.joined(separator: ", "))
        .accessibilityAddTraits(isPicked ? .isSelected : [])
        .accessibilityHint("Bookmark, learn or write about it")
    }

    /// The last few, on dark green, with a way to all of them.
    @ViewBuilder private var bookmarks: some View {
        let verses = store.library.bookmarks.keys.sorted()
        if !verses.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Bookmarks").font(.plain(15, .semibold)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    LinkButton(title: "See all", color: .blush) { app.sheet = .bookmarks }
                }
                ForEach(verses.prefix(3), id: \.self) { verse in
                    Button { app.open(verse) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Bible.name(verse)).font(.plain(15, .semibold))
                            Text(Bible.text(Passage(verse)) ?? "").font(.plain(15)).foregroundStyle(Color.onForest).lineLimit(3)
                        }
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(.white.opacity(0.1), in: .rect(cornerRadius: 16))
                        .contentShape(.rect)
                    }
                    .buttonStyle(Pressed())
                }
            }
            .foregroundStyle(Color.cream)
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 20)
            .background(Color.forest, in: .rect(cornerRadius: Theme.corner))
            .padding(.horizontal, Theme.margin)
            .padding(.top, 14)
        }
    }

    @ViewBuilder private var around: some View {
        let last = Bible.book(place.book)?.chapters ?? chapter.number
        HStack {
            if chapter.number > 1 { step(to: chapter.number - 1, icon: "arrow.left") }
            Spacer()
            if chapter.number < last { step(to: chapter.number + 1, icon: "arrow.right") }
        }
        .padding(.horizontal, 22)
        .padding(.top, 14)
    }

    private func step(to number: Int, icon: String) -> some View {
        let name = "\(Bible.book(place.book)?.chapterName ?? "") \(number)"
        return Button { go(place.book, number) } label: {
            HStack(spacing: 8) {
                if number < chapter.number { Image(systemName: icon) }
                Text(name)
                if number > chapter.number { Image(systemName: icon) }
            }
            .font(.plain(16, .semibold))
            .foregroundStyle(Color.sageDeep)
            .frame(minHeight: 48)
            .contentShape(.rect)
        }
        .buttonStyle(Pressed())
    }
}

/// What to do with a verse: bookmark it in a color, learn it by heart, share it or write about it.
private struct VerseActions: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    let verse: VerseRef
    let close: () -> Void
    @State private var asksToRemove = false

    private var color: BookmarkColor? { store.library.bookmarks[verse] }
    private var learning: LearningVerse? { store.library.learning.first { $0.ref == verse } }

    var body: some View {
        let text = Bible.text(Passage(verse)) ?? ""
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 0) {
                Text(Bible.name(verse)).font(.display(24)).foregroundStyle(Color.forest).accessibilityAddTraits(.isHeader)
                Spacer()
                ShareLink(item: "\(text)\n\(Bible.name(verse)), \(Bible.translation)") { Icon(name: "square.and.arrow.up") }
                    .accessibilityLabel("Share verse")
                IconButton(icon: "xmark", label: "Close verse actions", action: close)
            }
            .padding(.trailing, -13)
            HStack(spacing: 10) {
                wide(color == nil ? "Bookmark" : "Bookmarked", icon: color == nil ? "bookmark" : "bookmark.fill", isMain: true) {
                    if color == nil {
                        store.change { $0.bookmark(verse) }
                    } else if learning == nil {
                        store.change { $0.removeBookmark(verse) }
                    } else {
                        asksToRemove = true
                    }
                }
                .accessibilityLabel("Bookmark")
                .accessibilityAddTraits(color == nil ? [] : .isSelected)
                .confirmationDialog("You’re learning this verse", isPresented: $asksToRemove, titleVisibility: .visible) {
                    Button("Remove bookmark", role: .destructive) { store.change { $0.removeBookmark(verse) } }
                } message: {
                    Text("Without its bookmark, it no longer comes back for practice.")
                }
                wide("Write", icon: "pencil.line", isMain: false) { app.write(about: verse) }
                    .accessibilityLabel("Write about it")
            }
            colors
            Rule()
            Toggle(isOn: learns) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Learn by heart").font(.plain(16, .semibold))
                    Text(learning.map { "Next practice: \(Wording.day($0.due, in: store))" } ?? "It comes back for practice in Memorize")
                        .font(.plain(14)).foregroundStyle(Color.soft)
                }
            }
            .tint(.sageDeep)
            .frame(minHeight: 50)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .card()
        .padding(.horizontal, Theme.margin)
        .padding(.top, 8)
    }

    private var learns: Binding<Bool> {
        Binding {
            learning != nil
        } set: { isOn in
            let today = store.today
            store.change { isOn ? $0.learn(verse, today: today) : $0.stopLearning(verse) }
        }
    }

    private var colors: some View {
        Flow(spacing: 20) {
            ForEach(BookmarkColor.allCases) { choice in
                let isOn = color == choice
                Button { store.change { $0.bookmark(verse, choice) } } label: {
                    HStack(spacing: 7) {
                        Circle().fill(choice.color).frame(width: 22, height: 22)
                            .padding(3)
                            .overlay { if isOn { Circle().strokeBorder(Color.ink, lineWidth: 1.5) } }
                        Text(choice.title).font(.plain(15, isOn ? .semibold : .regular))
                    }
                    .frame(minHeight: Theme.touch)
                    .contentShape(.rect)
                }
                .buttonStyle(Pressed())
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Bookmark color")
    }

    private func wide(_ title: String, icon: String, isMain: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 15))
                Text(title).font(.plain(16, .semibold)).lineLimit(1).minimumScaleFactor(0.6)
            }
            .foregroundStyle(isMain ? Color.cream : .forest)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(isMain ? Color.forest : .tint, in: Capsule(style: .circular))
            .contentShape(.capsule)
        }
        .buttonStyle(Pressed())
    }
}
