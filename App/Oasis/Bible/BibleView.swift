import OasisCore
import SwiftUI

struct BibleView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @Environment(BibleReader.self) private var reader
    @State private var picked: VerseRef?

    private var place: VerseRef { store.library.place }
    private var chapter: Chapter? {
        reader.book?.id == place.book ? reader.chapters.first { $0.number == place.chapter } : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            bar
            if let chapter {
                ChapterView(chapter: chapter, place: place, picked: $picked, target: app.target, go: go)
                    .id("\(place.book).\(place.chapter)")
            } else {
                Color.clear
            }
            if let picked {
                Rule(isHorizon: true)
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
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Text("BSB").font(.plain(15, .medium)).accessibilityLabel(Bible.translation)
                Spacer()
                IconButton(icon: "magnifyingglass", label: "Search the Bible") { app.sheet = .search }
                IconButton(icon: "bookmark", label: "Kept verses") { app.sheet = .kept }
                Button { store.change { $0.bibleTextSize = ($0.bibleTextSize + 1) % 3 } } label: {
                    Text("Aa").font(.display(23)).frame(width: Theme.touch, height: Theme.touch).contentShape(.rect)
                }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .buttonStyle(Pressed())
                .accessibilityLabel("Text size")
                .accessibilityValue("\(store.library.bibleTextSize + 1) of 3")
            }
            .padding(.trailing, -13)
            Button { app.sheet = .books } label: {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(Bible.book(place.book)?.chapterName ?? place.book) \(place.chapter)")
                        .font(.display(52)).tracking(-1.1).lineLimit(1).minimumScaleFactor(0.5)
                    Image(systemName: "chevron.down").font(.system(size: 17, weight: .light))
                }
                .contentShape(.rect)
            }
            .buttonStyle(Pressed())
            .accessibilityHint("Chooses a book and a chapter")
            .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, Theme.margin)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }
}

/// One chapter, a verse at a time.
private struct ChapterView: View {
    @Environment(OasisStore.self) private var store
    let chapter: Chapter
    let place: VerseRef
    @Binding var picked: VerseRef?
    let target: VerseRef?
    let go: (String, Int) -> Void

    private var size: CGFloat { [21, 26, 32][min(max(store.library.bibleTextSize, 0), 2)] }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(chapter.blocks.enumerated()), id: \.offset) { _, block in
                        switch block {
                        case .heading(let text):
                            Text(text).font(.plain(15, .medium)).padding(.top, 20).padding(.bottom, 6)
                                .accessibilityAddTraits(.isHeader)
                        case .title(let text):
                            Text(text).font(.plain(15)).padding(.bottom, 6)
                        case .verse(let verse):
                            row(verse).id(verse.id)
                        }
                    }
                    around
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Theme.margin)
                .padding(.bottom, 24)
            }
            .onAppear { if place.verse > 1 { scroll.scrollTo("\(place.verse)", anchor: .center) } }
            .onChange(of: target) { _, target in
                if let target { withAnimation { scroll.scrollTo("\(target.verse)", anchor: .center) } }
            }
        }
    }

    private func row(_ verse: Verse) -> some View {
        let ref = VerseRef(place.book, chapter.number, verse.number), isPicked = picked == ref
        let mark = store.library.highlights[ref]
        return Button { picked = isPicked ? nil : ref } label: {
            Text(text(of: verse, mark: mark, isPicked: isPicked))
                .lineSpacing(size * 0.32)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: Theme.touch, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Verse \(verse.number). \(verse.plain)")
        .accessibilityValue(mark.map { "Highlighted, \($0.title)" } ?? "")
        .accessibilityAddTraits(isPicked ? .isSelected : [])
        .accessibilityHint("Highlight, save or learn it")
    }

    private func text(of verse: Verse, mark: Highlight?, isPicked: Bool) -> AttributedString {
        var number = AttributedString(verse.continues ? "" : "\(verse.number) ")
        number.font = .plain(13, .medium)
        number.baselineOffset = size * 0.28
        var words = AttributedString(verse.text.replacingOccurrences(of: "\n\t", with: "\n\u{2003}"))
        words.font = .reading(size)
        if isPicked { words.underlineStyle = .single }
        if let mark {
            number.backgroundColor = mark.color
            words.backgroundColor = mark.color
        }
        return number + words
    }

    @ViewBuilder private var around: some View {
        let last = Bible.book(place.book)?.chapters ?? chapter.number
        HStack {
            if chapter.number > 1 { step(to: chapter.number - 1, icon: "arrow.left") }
            Spacer()
            if chapter.number < last { step(to: chapter.number + 1, icon: "arrow.right") }
        }
        .padding(.top, 20)
    }

    private func step(to number: Int, icon: String) -> some View {
        let name = "\(Bible.book(place.book)?.chapterName ?? "") \(number)"
        return Button { go(place.book, number) } label: {
            HStack(spacing: 8) {
                if number < chapter.number { Image(systemName: icon) }
                Text(name)
                if number > chapter.number { Image(systemName: icon) }
            }
            .font(.plain(17, .medium))
            .frame(minHeight: 48)
            .contentShape(.rect)
        }
        .buttonStyle(Pressed())
    }
}

private struct VerseActions: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    let verse: VerseRef
    let close: () -> Void

    var body: some View {
        let text = Bible.text(Passage(verse)) ?? "", isSaved = store.library.saved.contains(verse)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 0) {
                Text("Verse \(verse.verse)").font(.display(26)).accessibilityAddTraits(.isHeader)
                Spacer()
                ShareLink(item: "\(text)\n\(Bible.name(verse)), \(Bible.translation)") { Icon(name: "square.and.arrow.up") }
                    .accessibilityLabel("Share verse")
                IconButton(icon: "xmark", label: "Close verse actions", action: close)
            }
            .padding(.trailing, -13)
            Flow(spacing: 20) {
                ForEach(Highlight.allCases) { highlight in
                    let isOn = store.library.highlights[verse] == highlight
                    Button { store.change { $0.mark(verse, highlight) } } label: {
                        HStack(spacing: 7) {
                            Circle().fill(highlight.color).frame(width: 22, height: 22)
                                .padding(3)
                                .overlay { if isOn { Circle().strokeBorder(Color.ink, lineWidth: 1.5) } }
                            Text(highlight.title).font(.plain(15, isOn ? .semibold : .regular))
                        }
                        .frame(minHeight: Theme.touch)
                        .contentShape(.rect)
                    }
                    .buttonStyle(Pressed())
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Highlight")
            Rule()
            Flow(spacing: 24) {
                action(isSaved ? "Saved" : "Save") { store.change { $0.toggleSaved(verse) } }
                    .accessibilityAddTraits(isSaved ? .isSelected : [])
                action("Learn by heart") {
                    let today = store.today
                    store.change { $0.learn(verse, today: today) }
                    app.practice(.learn, verse: verse)
                }
                action("Write about it") {
                    app.sheet = .entry(OasisCore.Entry(title: "On \(Bible.name(verse))", text: "", date: store.now, verse: verse))
                }
            }
        }
        .padding(.horizontal, Theme.margin)
        .padding(.vertical, 12)
    }

    private func action(_ title: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(title).font(.plain(17, .medium)).frame(minHeight: 48).contentShape(.rect)
        }
        .buttonStyle(Pressed())
    }
}
