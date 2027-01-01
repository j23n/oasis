import OasisCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @Environment(Reminders.self) private var reminders
    @Environment(HealthLog.self) private var health
    @Environment(\.scenePhase) private var phase

    var body: some View {
        @Bindable var app = app
        ZStack {
            if let problem = store.problem {
                ProblemView(problem: problem)
            } else if let run = app.run {
                RunView(model: run) { app.endRun(isDone: $0) }
                    .id(run.id)
                    .transition(.opacity)
            } else if let finished = app.finished {
                DoneView(finished: finished).transition(.opacity)
            } else if app.isWelcoming {
                WelcomeView().transition(.opacity)
            } else {
                tabs.transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: app.run?.id)
        .animation(.easeInOut(duration: 0.35), value: app.finished?.time)
        .animation(.easeInOut(duration: 0.35), value: app.isWelcoming)
        .page()
        // The clock and the battery are light on the dark steps.
        .preferredColorScheme(app.run?.isCalm == true ? .dark : .light)
        .sheet(item: $app.sheet) { sheet in
            content(of: sheet).page().preferredColorScheme(.light)
        }
        .task(id: phase) {
            switch phase {
            case .active: await app.enterForeground()
            case .background: app.leaveForeground()
            default: break
            }
        }
        .onChange(of: store.library.checkIns) { _, checkIns in reminders.update(for: checkIns) }
        .onChange(of: health.saving) { app.watch?.send() }
        .onChange(of: reminders.opened) { _, time in
            guard let time else { return }
            app.open(reminder: time)
            reminders.opened = nil
        }
    }

    private var tabs: some View {
        Group {
            switch app.tab {
            case .today: HomeView()
            case .bible: BibleView()
            case .journal: JournalView()
            case .memorize: MemorizeView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) { if !app.isWriting { TabBar() } }
    }

    @ViewBuilder private func content(of sheet: AppModel.Sheet) -> some View {
        switch sheet {
        case .edit(let time): EditCheckInView(time: time)
        case .entry(let entry): EntryView(entry: entry)
        case .mood(let place): MoodView(place: place)
        case .settings: SettingsView()
        case .health: HealthView()
        case .books: BookPicker(place: store.library.place) { app.open($0) }
        case .search: SearchView(query: Demo.query)
        case .bookmarks: BookmarksView()
        case .plan: PlanView()
        case .choosePlan: PlanView(page: .choose)
        case .prayer(let edit): PrayerSheet(edit: edit)
        case .person(let id): PersonView(id: id)
        }
    }
}

/// Floats over the screen, which fades out behind it.
struct TabBar: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppModel.Tab.allCases) { tab in
                let isOpen = tab == app.tab
                Button { app.tab = tab } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.icon).font(.system(size: 18)).frame(height: 22)
                        Text(tab.title).font(.plain(13, .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(isOpen ? Color(0x38492F) : .soft)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background { if isOpen { Capsule(style: .circular).fill(Color.tint) } }
                    .contentShape(.capsule)
                }
                .buttonStyle(Pressed())
                .accessibilityAddTraits(isOpen ? .isSelected : [])
                .accessibilityShowsLargeContentViewer { Label(tab.title, systemImage: tab.icon) }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .padding(6)
        .card(34)
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 2)
        .background {
            LinearGradient(colors: [paper.opacity(0), paper.opacity(0.94), paper], startPoint: UnitPoint(x: 0.5, y: 0.25), endPoint: UnitPoint(x: 0.5, y: 0.75))
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }

    /// The journal's page is white down to the edge.
    private var paper: Color { app.tab == .journal && app.isOnWhite ? .white : Color(0xF1EADD) }
}

/// Shown when the file with everything in it can't be read.
struct ProblemView: View {
    @Environment(OasisStore.self) private var store
    let problem: LibraryFile.Problem

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            Title(title).foregroundStyle(Color.forest)
            Explanation(text)
            Spacer()
            if problem != .tooNew { MainButton(title: "Try again") { store.load() } }
            if problem == .damaged { LinkButton(title: "Keep the file and start fresh") { store.startFresh() } }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
    }

    private var title: String {
        switch problem {
        case .tooNew: "Please update Oasis"
        case .damaged: "Your oasis can’t be read"
        case .closed: "Your oasis is still locked"
        }
    }

    private var text: String {
        switch problem {
        case .tooNew: "A newer version of the app saved your oasis. Nothing was changed."
        case .damaged: "The file with your pauses and journal is damaged. Nothing was deleted."
        case .closed: "iOS didn’t open the file yet. Unlock your phone and try again."
        }
    }
}
