import OasisCore
import SwiftUI

/// Today: the oasis, and the day as a list, in which one pause is open.
struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                heading
                OasisScene(
                    time: app.time,
                    visits: Dictionary(uniqueKeysWithValues: TimeOfDay.allCases.map { ($0, store.library.visits(to: $0)) }))
                    // Lower with large text, so that the button to begin stays in view.
                    .frame(height: typeSize.isAccessibilitySize ? 120 : 206)
                    .clipShape(.rect(cornerRadius: Theme.corner))
                    .animation(reduceMotion ? nil : .smooth(duration: 0.8), value: app.time)
                day
                verse
                if hasPlan { PlanCard() }
                anyTime
            }
            .padding(.horizontal, Theme.margin)
            .padding(.top, 6)
            .padding(.bottom, 16)
        }
    }

    private var heading: some View {
        HStack {
            VStack(alignment: .leading, spacing: 0) {
                Text(store.today.date(in: store.calendar).formatted(.dateTime.weekday(.wide).month(.wide).day())).font(.plain(15)).foregroundStyle(Color.soft)
                Title(store.library.name.isEmpty ? "Peace to you" : "Peace to you, \(store.library.name)", size: 28)
                    .foregroundStyle(Color.forest)
            }
            Spacer(minLength: 8)
            RoundButton(icon: "gearshape", label: "Settings") { app.sheet = .settings }
        }
        .padding(.horizontal, 6)
    }

    // MARK: The day

    private var day: some View {
        let pauses = store.library.ordered
        return VStack(spacing: 0) {
            ForEach(pauses) { pause in
                if pause.time != pauses.first?.time { Rule() }
                if pause.time == app.time { open(pause) } else { row(pause) }
            }
        }
        .padding(.vertical, 4)
        .card()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Today’s pauses")
    }

    private func isDone(_ pause: CheckIn) -> Bool { store.library.isDone(pause.time, on: store.today) }

    private func mark(_ pause: CheckIn) -> some View {
        let isDone = isDone(pause)
        return Image(systemName: isDone ? "checkmark" : pause.time.icon)
            .font(.system(size: 14, weight: isDone ? .semibold : .regular))
            .foregroundStyle(isDone ? Color.white : .sageDeep)
            .frame(width: 32, height: 32)
            .background(isDone ? Color.sageDeep : .tint, in: .circle)
            .accessibilityHidden(true)
    }

    private func row(_ pause: CheckIn) -> some View {
        Button { withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) { app.time = pause.time } } label: {
            HStack(spacing: 12) {
                mark(pause)
                Text(pause.time.title).font(.plain(17, .semibold)).foregroundStyle(Color.forest)
                Spacer(minLength: 8)
                Text(store.label(minute: pause.minute)).font(.plain(15)).foregroundStyle(Color.soft)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .frame(minHeight: 54)
            .contentShape(.rect)
        }
        .buttonStyle(Pressed())
        .accessibilityLabel("\(pause.time.title), \(store.label(minute: pause.minute))")
        .accessibilityValue(isDone(pause) ? "Done today" : "")
        .accessibilityHint("Opens this pause")
    }

    private func open(_ pause: CheckIn) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                mark(pause)
                VStack(alignment: .leading, spacing: 1) {
                    Title(pause.time.title, size: 28).foregroundStyle(Color.forest)
                    Text(store.label(minute: pause.minute) + (isDone(pause) ? ", done today" : ""))
                        .font(.plain(15)).foregroundStyle(Color.soft)
                }
                Spacer(minLength: 8)
                RoundButton(icon: "slider.horizontal.3", label: "Change this pause", look: .flat) { app.sheet = .edit(pause.time) }
            }
            StepIcons(steps: pause.steps)
            MainButton(title: "\(isDone(pause) ? "Again" : "Begin"), \(Wording.minutes(pause.total))") { app.begin(pause.time) }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 16)
    }

    // MARK: Under it

    private var hasPlan: Bool { store.library.planNext != nil }

    /// On dark green, or on a white card when the plan's card is the dark one.
    private var verse: some View {
        let passage = Content.reading(for: app.time, on: store.today, in: store.calendar)
        return Button { app.open(passage.first) } label: {
            VStack(alignment: .leading, spacing: 8) {
                Text("Verse for today").font(.plain(14)).foregroundStyle(hasPlan ? Color.soft : .onForest)
                Text(Bible.text(passage) ?? "").font(.display(21)).lineSpacing(4).multilineTextAlignment(.leading)
                Text(Bible.name(passage)).font(.plain(14)).foregroundStyle(hasPlan ? Color.soft : .onForest)
            }
            .foregroundStyle(hasPlan ? Color.forest : .cream)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background {
                if hasPlan {
                    Color.clear.card()
                } else {
                    LinearGradient(colors: [.forest, Color(0x4D6046)], startPoint: .topLeading, endPoint: .bottomTrailing)
                        .clipShape(.rect(cornerRadius: Theme.corner))
                }
            }
        }
        .buttonStyle(Pressed())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens it in the Bible")
    }

    private var anyTime: some View {
        VStack(alignment: .leading, spacing: 10) {
            SmallHeading("Any time")
            Flow(spacing: 8, lineSpacing: 8) {
                ForEach(Practice.allCases.filter { $0 != .learn }) { practice in
                    PracticePill(title: practice.title, icon: practice.icon, color: practice.color) { app.practice(practice) }
                }
                PracticePill(title: "Reading plan", icon: "text.book.closed", color: Practice.scripture.color) { app.sheet = .plan }
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 6)
    }
}

/// The steps of a pause next to each other, over the whole width. More than four can be scrolled,
/// and large text names them on lines of their own.
struct StepIcons: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let steps: [Practice]

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                Flow(spacing: 10, lineSpacing: 10) { ForEach(steps) { Tile(icon: $0.icon, color: $0.color, side: 46) } }
                Text(steps.map(\.title).formatted(.list(type: .and, width: .narrow))).font(.plain(14, .medium))
            }
            .accessibilityElement(children: .combine)
        } else if steps.count > 4 || typeSize >= .xxLarge {
            ScrollView(.horizontal) { HStack(alignment: .top, spacing: 14) { ForEach(steps) { cell($0).frame(minWidth: 84) } } }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        } else {
            HStack(alignment: .top, spacing: 4) { ForEach(steps) { cell($0).frame(maxWidth: .infinity) } }
        }
    }

    private func cell(_ step: Practice) -> some View {
        VStack(spacing: 6) {
            Tile(icon: step.icon, color: step.color, side: 46)
            Text(step.title).font(.plain(14, .medium)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .combine)
    }
}
