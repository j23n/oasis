import OasisCore
import SwiftUI

/// The tree that grew, large.
struct DoneView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @Environment(Reminders.self) private var reminders
    @Environment(HealthLog.self) private var health
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let time: TimeOfDay
    @State private var hasGrown = false
    @State private var offer: AppModel.Offer?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Title(title, size: 52)
                .padding(.horizontal, Theme.margin)
                .padding(.top, 24)
            scene
            VStack(alignment: .leading, spacing: 16) {
                Explanation(text)
                if let offer { offerView(offer) }
            }
            .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
            .padding(.horizontal, Theme.margin)
            PillButton(title: "Back to your oasis") { app.closeFinished() }
                .padding(.horizontal, Theme.margin)
                .padding(.vertical, 16)
        }
        .onAppear {
            offer = app.offer
            withAnimation(reduceMotion ? nil : .smooth(duration: 1.6)) { hasGrown = true }
        }
        .sensoryFeedback(.success, trigger: hasGrown)
    }

    private var visits: Int { store.library.visits(to: time) }

    private var title: String { "Your \(time.tree.name) has \(visits < 2 ? "sprouted" : "grown")" }

    private var text: String {
        guard let next = store.library.next(on: store.today) else { return "That was the last check-in today. Rest well." }
        return "Next is \(next.time.title.lowercased()), at \(store.label(minute: next.minute)). If you miss it, nothing wilts."
    }

    /// A young tree is drawn larger, and each kind so that it fills the sky.
    private var treeSize: CGFloat {
        guard visits >= 6 else { return 1.9 }
        return switch time {
        case .morning: 1.5
        case .midday: 1.04
        case .evening: 1.8
        case .night: 1.4
        }
    }

    private var scene: some View {
        GeometryReader { space in
            let scale = max(0.3, min(space.size.width / 390, (space.size.height - 49) / 352))
            Sky(x: space.size.width / 2, height: (hasGrown ? 210 : 90) * scale, radius: 120 * scale) {
                TreeView(tree: time.tree, visits: visits, scale: scale * treeSize, theme: Theme(time))
                    .scaleEffect(hasGrown ? 1 : 0.86, anchor: .bottom)
            }
        }
    }

    private func offerView(_ offer: AppModel.Offer) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Rule().padding(.bottom, 12)
            Text(offer == .reminders
                ? "Would a quiet reminder help, at the times you chose?"
                : "Save your quiet time to Apple Health as mindful minutes?")
                .font(.plain(17))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 26) {
                LinkButton(title: offer == .reminders ? "Remind me" : "Save it") {
                    answer(offer)
                    Task {
                        switch offer {
                        case .reminders: await reminders.ask(for: store.library.checkIns)
                        case .health:
                            await health.turnOn()
                            app.saveQuiet()
                        }
                    }
                }
                LinkButton(title: "No, thanks", isOn: false) { answer(offer) }
            }
        }
    }

    private func answer(_ offer: AppModel.Offer) {
        app.settle(offer)
        withAnimation { self.offer = nil }
    }
}
