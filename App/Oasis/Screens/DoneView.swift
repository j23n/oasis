import OasisCore
import SwiftUI

/// The tree that grew, large.
struct DoneView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @Environment(Reminders.self) private var reminders
    @Environment(HealthLog.self) private var health
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let finished: AppModel.Finished
    @State private var hasGrown = false
    @State private var offer: AppModel.Offer?

    private var time: TimeOfDay { finished.time }
    private var visits: Int { store.library.visits(to: time) }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Title("Your \(time.tree.name) has \(visits < 2 ? "sprouted" : "grown")", size: 38).foregroundStyle(Color.forest)
                        Explanation(text)
                    }
                    .padding(.horizontal, 6)
                    scene.frame(height: 300).clipShape(.rect(cornerRadius: Theme.corner))
                    mood
                    if let offer { offerView(offer) }
                }
                .padding(.horizontal, Theme.margin)
                .padding(.vertical, 20)
            }
            .scrollBounceBehavior(.basedOnSize)
            MainButton(title: "Back to your oasis") { app.closeFinished() }
                .padding(.horizontal, Theme.margin)
                .padding(.vertical, 10)
        }
        .onAppear {
            offer = app.offer
            withAnimation(reduceMotion ? nil : .smooth(duration: 1.6)) { hasGrown = true }
        }
    }

    private var text: String {
        var parts: [String] = []
        if finished.minutes > 0, health.isSaving(.minutes), !health.denied.contains(.minutes) {
            parts.append("\(Wording.minutes(finished.minutes)) of quiet, saved to Apple Health.")
        }
        if let next = store.library.next(after: store.minute, on: store.today) {
            parts.append("Next is \(next.time.title), at \(store.label(minute: next.minute)). If you miss it, nothing wilts.")
        } else {
            parts.append("That was the last pause today. Rest well.")
        }
        return parts.joined(separator: " ")
    }

    private var scene: some View {
        GeometryReader { space in
            let theme = Theme(time), ground: CGFloat = 44, room = space.size.height - ground
            Landscape(
                theme: theme, x: space.size.width * (theme.isMoon ? 0.74 : 0.5),
                height: theme.isMoon ? room * 0.78 : room * (hasGrown ? 0.62 : 0.3), radius: theme.isMoon ? 34 : 82, ground: ground
            ) {
                TreeView(tree: time.tree, visits: visits, scale: min(2, (room - 20) / time.tree.height(visits: visits)), theme: theme)
                    .scaleEffect(hasGrown ? 1 : 0.84, anchor: .bottom)
            }
        }
    }

    private var mood: some View {
        Button { app.sheet = .mood(.pause) } label: {
            HStack(spacing: 14) {
                Tile(icon: "face.smiling", color: .goldText, side: 44)
                VStack(alignment: .leading, spacing: 1) {
                    Text(finished.mood?.title ?? "How are you now?").font(.plain(17, .semibold)).foregroundStyle(Color.forest)
                    Text(finished.mood == nil ? "Only if you like" : "Tap to change").font(.plain(14)).foregroundStyle(Color.soft)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .medium)).foregroundStyle(Color.soft)
            }
            .padding(14)
            .contentShape(.rect)
            .card()
        }
        .buttonStyle(Pressed())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private func offerView(_ offer: AppModel.Offer) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(offer == .reminders
                ? "Would a quiet reminder help, at the times you chose?"
                : "Save your quiet time to Apple Health as mindful minutes?")
                .font(.plain(16))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 26) {
                LinkButton(title: offer == .reminders ? "Remind me" : "Save it") {
                    answer(offer)
                    Task {
                        switch offer {
                        case .reminders: await reminders.ask(for: store.library.checkIns)
                        case .health:
                            await health.set(.minutes, true)
                            app.saveQuiet()
                        // Only the journal asks for this.
                        case .day: break
                        }
                    }
                }
                LinkButton(title: "No, thanks", color: .soft) { answer(offer) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 4)
        .card()
    }

    private func answer(_ offer: AppModel.Offer) {
        app.settle(offer)
        withAnimation { self.offer = nil }
    }
}
