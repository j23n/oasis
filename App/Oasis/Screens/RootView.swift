import OasisCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @Environment(Reminders.self) private var reminders
    @Environment(\.scenePhase) private var phase

    var body: some View {
        @Bindable var app = app
        ZStack {
            if let problem = store.problem {
                ProblemView(problem: problem)
            } else if let run = app.run {
                RunView(model: run) { app.endRun(isDone: $0) }
                    .environment(\.theme, Theme(run.look))
                    .id(run.id)
                    .transition(.opacity)
            } else if let finished = app.finished {
                DoneView(time: finished.time)
                    .environment(\.theme, Theme(finished.time))
                    .transition(.opacity)
            } else {
                tabs.transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: app.run?.id)
        .animation(.easeInOut(duration: 0.35), value: app.finished)
        .environment(\.theme, Theme(app.time))
        .page()
        .sheet(item: $app.sheet) { sheet in
            content(of: sheet)
                .environment(\.theme, Theme(app.time))
                .page()
        }
        .task(id: phase) {
            switch phase {
            case .active: await app.enterForeground()
            case .background: store.saveNow()
            default: break
            }
        }
        .onChange(of: store.library.checkIns) { _, checkIns in reminders.update(for: checkIns) }
        .onChange(of: reminders.opened) { _, time in
            guard let time else { return }
            app.open(reminder: time)
            reminders.opened = nil
        }
    }

    private var tabs: some View {
        VStack(spacing: 0) {
            Group {
                switch app.tab {
                case .oasis: HomeView()
                case .practices: PracticesView()
                case .bible: BibleView()
                case .journal: JournalView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if app.tab != .oasis { Rule(isHorizon: true) }
            TabBar()
        }
    }

    @ViewBuilder private func content(of sheet: AppModel.Sheet) -> some View {
        switch sheet {
        case .edit(let time): EditCheckInView(time: time).environment(\.theme, Theme(time))
        case .entry(let entry): EntryView(entry: entry)
        case .settings: SettingsView()
        case .books: BookPicker()
        case .search:
            #if DEBUG
            SearchView(query: Demo.query)
            #else
            SearchView()
            #endif
        case .kept: KeptVersesView()
        }
    }
}

struct TabBar: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppModel.Tab.allCases) { tab in
                let isOpen = tab == app.tab
                Button { app.tab = tab } label: {
                    VStack(spacing: 8) {
                        Circle().fill(isOpen ? theme.accent : .clear).frame(width: 7, height: 7)
                        Text(tab.title).font(.plain(15, isOpen ? .medium : .regular)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .contentShape(.rect)
                }
                .buttonStyle(Pressed())
                .accessibilityAddTraits(isOpen ? .isSelected : [])
                .accessibilityShowsLargeContentViewer { Text(tab.title) }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }
}

/// Shown when the file with everything in it can't be read.
struct ProblemView: View {
    @Environment(OasisStore.self) private var store
    let problem: LibraryFile.Problem

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            Title(title)
            Explanation(text)
            Spacer()
            if problem != .tooNew { PillButton(title: "Try again") { store.load() } }
            if problem == .damaged { LinkButton(title: "Keep the file and start fresh") { store.startFresh() } }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.margin)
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
        case .damaged: "The file with your check-ins and journal is damaged. Nothing was deleted."
        case .closed: "iOS didn’t open the file yet. Unlock your phone and try again."
        }
    }
}
