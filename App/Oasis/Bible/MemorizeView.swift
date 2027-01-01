import OasisCore
import SwiftUI

/// The verses someone learns by heart, and one of them to practice.
struct MemorizeView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @State private var words = HiddenWords("")
    @State private var praise: String?

    private var verses: [LearningVerse] { store.library.learning.sorted { ($0.due, $0.ref) < ($1.due, $1.ref) } }
    /// The open verse, or the next one to practice when that one is no longer learned.
    private var open: VerseRef? { verses.first { $0.ref == app.memorizing }?.ref ?? verses.first?.ref }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Title("Memorize").foregroundStyle(Color.forest)
                    Text("Hide the words, keep the Word.").font(.plain(16)).foregroundStyle(Color.soft)
                }
                .padding(.horizontal, 6)
                if let verse = open {
                    list(verse)
                    LearningCard(words: $words, verse: verse)
                    LevelPicker(words: $words)
                    if let praise { Explanation(praise).frame(maxWidth: .infinity).multilineTextAlignment(.center) }
                    if words.level == .recall { buttons(verse) }
                } else {
                    empty
                }
                another
            }
            .padding(.horizontal, Theme.margin)
            .padding(.top, 6)
            .padding(.bottom, 16)
        }
        .onChange(of: open, initial: true) { _, verse in if let verse { choose(verse) } }
        .onChange(of: words.level) { _, level in if level != .read { praise = nil } }
    }

    private func choose(_ verse: VerseRef) {
        app.memorizing = verse
        praise = nil
        let isNew = verses.first { $0.ref == verse }?.level == 0
        words = HiddenWords(Bible.text(Passage(verse)) ?? "", level: isNew ? .read : .hints)
    }

    private func list(_ open: VerseRef) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(verses) { item in
                    let isOn = item.ref == open
                    Button { choose(item.ref) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Bible.name(item.ref)).font(.plain(15, .semibold))
                            Text("Next: \(Wording.day(item.due, in: store))").font(.plain(14)).foregroundStyle(isOn ? Color.onForest : .soft)
                        }
                        .foregroundStyle(isOn ? Color.cream : .ink)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .frame(minWidth: 168, minHeight: 66, alignment: .leading)
                        .background(isOn ? Color.forest : .white, in: .rect(cornerRadius: 20))
                        .contentShape(.rect)
                    }
                    .buttonStyle(Pressed())
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                    .contextMenu { Button("Stop learning", systemImage: "xmark") { stop(item.ref) } }
                    .accessibilityAction(named: "Stop learning") { stop(item.ref) }
                }
            }
            .padding(.horizontal, Theme.margin)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Theme.margin)
    }

    private func stop(_ verse: VerseRef) {
        store.change { $0.stopLearning(verse) }
    }

    /// The way to the bookmarks that aren't learned yet.
    @ViewBuilder private var another: some View {
        let count = store.library.bookmarks.count - verses.count
        if count > 0 {
            Button { app.sheet = .bookmarks } label: {
                HStack(spacing: 12) {
                    Image(systemName: "bookmark").font(.system(size: 17)).foregroundStyle(Color.goldText)
                    Text(verses.isEmpty ? "Learn a bookmark" : "Learn another bookmark").font(.plain(16, .semibold))
                    Spacer()
                    Text("\(count)").font(.plain(15)).foregroundStyle(Color.soft)
                    Image(systemName: "chevron.right").font(.system(size: 14)).foregroundStyle(Color.soft)
                }
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity, minHeight: 56)
                .card(20)
                .contentShape(.rect)
            }
            .buttonStyle(Pressed())
        }
    }

    @ViewBuilder private func buttons(_ verse: VerseRef) -> some View {
        MainButton(title: "I remembered it") { practiced(verse, remembered: true) }
        LinkButton(title: "Not yet") { practiced(verse, remembered: false) }.frame(maxWidth: .infinity)
    }

    private func practiced(_ verse: VerseRef, remembered: Bool) {
        let today = store.today
        store.change { $0.practiced(verse, remembered: remembered, on: today, in: store.calendar) }
        let next = store.library.learning.first { $0.ref == verse }.map { Wording.day($0.due, in: store) } ?? "tomorrow"
        words.level = .read
        praise = remembered ? "Well remembered. It comes back \(next)." : "It is yours a little more each time. It comes back \(next)."
    }

    private var empty: some View {
        let verse = Content.reading(for: app.time, on: store.today, in: store.calendar).passage.first
        return VStack(alignment: .leading, spacing: 16) {
            Text(Bible.name(verse)).font(.plain(15, .semibold)).foregroundStyle(Color.goldText)
            Text(Bible.text(Passage(verse)) ?? "").font(.display(26)).lineSpacing(5)
            Explanation("Start with this one, or choose another in the Bible: tap a verse, then Learn by heart.")
            MainButton(title: "Learn this verse") {
                let today = store.today
                store.change { $0.learn(verse, today: today) }
                choose(verse)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .card()
    }
}
