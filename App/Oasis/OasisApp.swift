import OasisCore
import SwiftUI

@main
struct OasisApp: App {
    @State private var app = AppModel.start()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(app.store)
                .environment(app.reminders)
                .environment(app.health)
                .environment(app.reader)
                .environment(app.recorder)
                .environment(app.player)
        }
    }
}
