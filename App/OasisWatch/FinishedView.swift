import OasisCore
import SwiftUI

/// The tree that grew. After it come a mood, if someone likes, and once the question about reminders.
struct FinishedView: View {
    private enum Part { case tree, mood, reminders }

    @Environment(WatchModel.self) private var app
    @Environment(OasisStore.self) private var store
    let finished: WatchModel.Finished
    @State private var part = WatchDemo.show == "mood" ? Part.mood : WatchDemo.show == "offer" ? .reminders : .tree

    private var time: TimeOfDay { finished.time }

    var body: some View {
        switch part {
        case .tree: tree
        case .mood:
            WatchMoodView(level: finished.mood?.pleasantness ?? 1) { level in
                if let level { app.set(Mood(level)) }
                part = .tree
            }
        case .reminders: reminders
        }
    }

    private var tree: some View {
        let visits = store.library.visits(to: time), isMoon = Theme(time).isMoon
        return VStack(alignment: .leading, spacing: 5) {
            WatchTitle("Your \(time.tree.name)\nhas \(visits < 2 ? "sprouted" : "grown")", size: 24)
                .foregroundStyle(isMoon ? Color.cream : .forest)
            Text(next).font(.plain(15 * max(0.9, WatchTitle.scale))).foregroundStyle(isMoon ? Color.onForest : .soft)
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                WatchRound(
                    icon: finished.mood == nil ? "face.smiling" : "checkmark", label: finished.mood?.title ?? "How are you now?", look: .card
                ) { part = .mood }
                WatchButton(title: "Done", isCalm: isMoon) {
                    if app.offersReminders { part = .reminders } else { app.closeFinished() }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .watchMargins()
        .background { WatchScene(time: time, visits: visits, place: 0.8) }
        .clock(isOnDark: isMoon)
    }

    private var next: String {
        guard let next = store.library.next(after: store.minute, on: store.today) else { return "Rest well." }
        return "Next: \(next.time.shortTitle)\n\(store.label(minute: next.minute))"
    }

    private var reminders: some View {
        VStack(alignment: .leading, spacing: 6) {
            WatchTitle("Would a quiet reminder help?", size: 22).foregroundStyle(Color.forest).padding(.horizontal, 5)
            Spacer(minLength: 0)
            WatchButton(title: "Remind me") { answer(true) }
            WatchButton(title: "No, thanks", look: .quiet) { answer(false) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .watchMargins()
        .background { Color.cream.ignoresSafeArea() }
        .clock(isOnDark: false)
    }

    private func answer(_ isWanted: Bool) {
        Task {
            await app.answerReminders(isWanted)
            app.closeFinished()
        }
    }
}

/// How pleasant it is, with the crown. The words and the causes stay on the iPhone.
struct WatchMoodView: View {
    /// Nothing when the person goes back without choosing.
    let done: (Int?) -> Void
    @State private var value: Double
    @FocusState private var isFocused: Bool

    init(level: Int, done: @escaping (Int?) -> Void) {
        _value = State(initialValue: Double(level))
        self.done = done
    }

    private var level: Int { Int(value.rounded()) }

    var body: some View {
        VStack(spacing: 6) {
            Spacer()
            WatchTitle(Mood.name(level), size: 21).lineLimit(1).foregroundStyle(Color.forest).multilineTextAlignment(.center)
            HStack(spacing: 5) {
                ForEach(Array(Mood.range), id: \.self) { step in
                    Circle().fill(step == level ? Color.sageDeep : .sage.opacity(0.35))
                        .frame(width: step == level ? 9 : 6, height: step == level ? 9 : 6)
                }
            }
            .frame(height: 12)
            HStack(spacing: 6) {
                WatchRound(icon: "xmark", label: "Back", look: .quiet) { done(nil) }
                WatchButton(title: "Save") { done(level) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .watchMargins()
        .background { sky }
        .clock(isOnDark: false)
        .focusable()
        .focused($isFocused)
        .digitalCrownRotation($value, from: -3, through: 3, by: 1, sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
        .onAppear { isFocused = true }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("How do you feel right now?")
        .accessibilityValue(Mood.name(level))
        .accessibilityAdjustableAction { direction in
            value = Double(min(3, max(-3, level + (direction == .increment ? 1 : -1))))
        }
    }

    private var sky: some View {
        GeometryReader { space in
            let index = level + 3, side = space.size.width / 208, base = space.size.height - 118
            ZStack(alignment: .topLeading) {
                MoodColor.skies[index]
                ZStack {
                    Circle().fill(MoodColor.suns[index].opacity(0.25)).frame(width: 90 * side, height: 90 * side)
                    Circle().fill(MoodColor.suns[index]).frame(width: 68 * side, height: 68 * side)
                }
                .position(x: space.size.width / 2, y: base - CGFloat(index * 9 - 20) * side)
                .frame(width: space.size.width, height: base)
                .clipped()
                Rectangle().fill(Color(0x8FB6B2)).frame(height: 4).offset(y: base)
                Color(0xF3EFE4).offset(y: base + 4)
            }
            .animation(.smooth(duration: 0.4), value: level)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
