import OasisCore
import SwiftUI

@main
struct OasisWatchApp: App {
    @State private var app = WatchModel.start()

    var body: some Scene {
        WindowGroup {
            WatchRootView().environment(app).environment(app.store)
        }
    }
}

struct WatchRootView: View {
    @Environment(WatchModel.self) private var app
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            if app.store.problem == .tooNew {
                Text("Please update Oasis on your watch.").font(.plain(17)).multilineTextAlignment(.center)
            } else if let run = app.run {
                NavigationStack { WatchRunView(run: run) { app.endRun(isDone: $0) } }.id(run.id).transition(.opacity)
            } else if let finished = app.finished {
                NavigationStack { FinishedView(finished: finished) }.transition(.opacity)
            } else {
                NavigationStack { HomePages() }.transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: app.run?.id)
        .animation(.easeInOut(duration: 0.35), value: app.finished?.time)
        .task(id: phase) {
            switch phase {
            case .active: await app.enterForeground()
            case .background:
                app.run?.leaveForeground()
                app.store.saveNow()
            default: break
            }
        }
        .onChange(of: app.store.library.checkIns) { _, checkIns in app.reminders.update(for: checkIns) }
        .onChange(of: app.reminders.opened) { _, time in
            guard let time else { return }
            app.open(reminder: time)
            app.reminders.opened = nil
        }
    }
}
