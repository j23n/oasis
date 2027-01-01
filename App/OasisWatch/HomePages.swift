import OasisCore
import SwiftUI

/// The pause that fits the time. The crown turns to the day's verse, and then to the whole day.
struct HomePages: View {
    private enum Page { case today, verse, day }

    @Environment(WatchModel.self) private var app
    @State private var page = Page.today

    var body: some View {
        TabView(selection: $page) {
            TodayPage().tag(Page.today)
            VersePage().tag(Page.verse)
            DayPage { time in
                app.choose(time)
                withAnimation { page = .today }
            }
            .tag(Page.day)
        }
        .tabViewStyle(.verticalPage)
        .clock(isOnDark: page == .verse || (page == .today && Theme(app.time).isMoon))
        .onChange(of: app.reminders.opened) { page = .today }
        .onAppear {
            guard app.isDemo else { return }
            if WatchDemo.show == "day" { page = .day }
            if WatchDemo.show.hasPrefix("verse") { page = .verse }
        }
    }
}

private struct TodayPage: View {
    @Environment(WatchModel.self) private var app
    @Environment(OasisStore.self) private var store

    var body: some View {
        let time = app.time, theme = Theme(time), pause = store.library.checkIn(time).onWatch, isDone = app.isDone(time)
        VStack(alignment: .leading, spacing: 4) {
            WatchTitle(time.twoLines, size: 28).foregroundStyle(theme.isMoon ? Color.cream : .forest)
            Text(isDone ? "Done for today" : Wording.minutes(pause.total))
                .font(.plain(15)).foregroundStyle(theme.isMoon ? Color.onForest : .soft)
            Spacer(minLength: 0)
            if !isDone { WatchButton(title: "Begin", isCalm: theme.isMoon) { app.begin(time) } }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .watchMargins()
        .background { WatchScene(time: time, visits: store.library.visits(to: time), showsWater: isDone) }
    }
}

extension TimeOfDay {
    /// The trees stand on the right, so a long name takes two lines.
    var twoLines: String { title.replacingOccurrences(of: " ", with: "\n") }
}

/// The same verse as on the iPhone. A long one can be scrolled.
private struct VersePage: View {
    @Environment(WatchModel.self) private var app
    @State private var words = ""

    var body: some View {
        let passage = app.reading
        ViewThatFits(in: .vertical) {
            verse(passage, size: 22).padding(.bottom, 15)
            verse(passage, size: 19).padding(.bottom, 15)
            verse(passage, size: 17.5).padding(.bottom, 15)
            ScrollView { verse(passage, size: 19).padding(.bottom, 20) }
        }
        // Down to just above the round corners, so that fewer verses have to scroll.
        .ignoresSafeArea(.container, edges: .bottom)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            LinearGradient(colors: [.forest, Color(0x4D6046)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
        }
        // Finding a verse reads its whole book.
        .task(id: passage) { words = await Task.detached { Bible.text(passage) ?? "" }.value }
    }

    private func verse(_ passage: Passage, size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Verse for today").font(.plain(14)).foregroundStyle(Color.onForest)
            Text(words).font(.display(size * WatchTitle.scale)).lineSpacing(2).foregroundStyle(Color.cream)
                .fixedSize(horizontal: false, vertical: true)
            Text(Bible.name(passage)).font(.plain(14)).foregroundStyle(Color.onForest)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .accessibilityElement(children: .combine)
    }
}

/// The four pauses of the day, and what can be done on its own.
private struct DayPage: View {
    private static let practices: [Practice] = [.breathe, .silence, .prayer, .journaling]

    @Environment(WatchModel.self) private var app
    @Environment(OasisStore.self) private var store
    let choose: (TimeOfDay) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                card(store.library.ordered) { checkIn in
                    let isDone = app.isDone(checkIn.time)
                    row(
                        isDone ? "checkmark" : checkIn.time.icon, checkIn.time.shortTitle,
                        isDone ? "" : store.label(minute: checkIn.minute), isDone: isDone
                    ) { choose(checkIn.time) }
                    .accessibilityValue(isDone ? "Done" : store.label(minute: checkIn.minute))
                }
                Text("On its own").font(.plain(14, .semibold)).foregroundStyle(Color.soft)
                    .padding(.leading, 8).padding(.top, 8).accessibilityAddTraits(.isHeader)
                card(Self.practices) { practice in
                    row(practice == .journaling ? "mic" : practice.icon, practice == .journaling ? "Journal" : practice.title) {
                        app.practice(practice)
                    }
                }
                if spoken > 0 {
                    Text(spoken == 1 ? "1 entry is waiting for your iPhone." : "\(spoken) entries are waiting for your iPhone.")
                        .font(.plain(14)).foregroundStyle(Color.soft).multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity).padding(.top, 8)
                }
            }
            .padding(.horizontal, 9)
            .padding(.bottom, 20)
        }
        .background { LinearGradient(colors: [.cream, .sand], startPoint: .top, endPoint: .bottom).ignoresSafeArea() }
    }

    private var spoken: Int { Set(app.phone.waiting.compactMap { $0.entry?.recording == nil ? nil : $0.entry?.id }).count }

    private func card<Item: Identifiable>(_ items: [Item], @ViewBuilder _ content: @escaping (Item) -> some View) -> some View {
        VStack(spacing: 0) {
            ForEach(items) { item in
                if item.id != items.first?.id { Rectangle().fill(Color.rule).frame(height: 1) }
                content(item)
            }
        }
        .background(.white, in: .rect(cornerRadius: 20))
    }

    private func row(
        _ icon: String, _ title: String, _ detail: String = "", isDone: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: icon).font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isDone ? Color.cream : .sageDeep)
                    .frame(width: 26, height: 26)
                    .background(isDone ? Color.sageDeep : .tint, in: .circle)
                let name = Text(title).font(.plain(16, .semibold)).foregroundStyle(Color.forest).lineLimit(1)
                let note = Text(detail).font(.plain(14)).foregroundStyle(Color.soft).lineLimit(1)
                // On a small watch the time goes under the name.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 4) {
                        name
                        Spacer(minLength: 0)
                        note
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        name.minimumScaleFactor(0.8)
                        if !detail.isEmpty { note }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 46)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
