import OasisCore
import SwiftUI

/// Today: the oasis, and the day's pauses as tabs, of which one is open.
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
        let pause = store.library.checkIn(app.time)
        return VStack(spacing: 0) {
            tabs
            open(pause)
        }
        .card()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Today’s pauses")
    }

    private func isDone(_ pause: CheckIn) -> Bool { store.library.isDone(pause.time, on: store.today) }

    /// In one line, or in two lines when the names don't fit. Large text stops growing here, and a long
    /// press shows a name larger, as in iOS's own tab bars.
    private var tabs: some View {
        let pauses = store.library.ordered
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                ForEach(pauses) { pause in
                    tab(pause, in: .rect(topLeadingRadius: 18, topTrailingRadius: 18)) {
                        VStack(spacing: 3) {
                            mark(pause)
                            name(pause).fixedSize()
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 8)
                    }
                }
            }
            .padding([.horizontal, .top], 6)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 2), spacing: 0) {
                ForEach(pauses) { pause in
                    tab(pause, in: .rect(cornerRadius: 18)) {
                        HStack(spacing: 6) {
                            mark(pause)
                            name(pause).minimumScaleFactor(0.7)
                        }
                        .padding(.horizontal, 6)
                        .frame(minHeight: 48)
                    }
                }
            }
            .padding(6)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .background(Color.tint, in: .rect(topLeadingRadius: Theme.corner, topTrailingRadius: Theme.corner))
    }

    private func tab(_ pause: CheckIn, in shape: some Shape, @ViewBuilder label: () -> some View) -> some View {
        let isOpen = pause.time == app.time
        return Button { withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { app.time = pause.time } } label: {
            label()
                .frame(maxWidth: .infinity)
                .background { if isOpen { shape.fill(.white) } }
                .contentShape(.rect)
        }
        .buttonStyle(Pressed())
        .accessibilityLabel("\(pause.time.title), \(store.label(minute: pause.minute))")
        .accessibilityValue(isDone(pause) ? "Done today" : "")
        .accessibilityAddTraits(isOpen ? .isSelected : [])
        .accessibilityShowsLargeContentViewer { Label(pause.time.title, systemImage: pause.time.icon) }
    }

    private func name(_ pause: CheckIn) -> some View {
        Text(pause.time.title).font(.plain(14, .semibold)).lineLimit(1).foregroundStyle(Color.forest)
    }

    private func mark(_ pause: CheckIn) -> some View {
        let isDone = isDone(pause)
        return Image(systemName: isDone ? "checkmark" : pause.time.icon)
            .font(.system(size: isDone ? 12 : 18, weight: isDone ? .semibold : .regular))
            .foregroundStyle(isDone ? Color.white : .sageDeep)
            .frame(width: 24, height: 24)
            .background(isDone ? Color.sageDeep : .clear, in: .circle)
            .accessibilityHidden(true)
    }

    /// Its name is on the tab, so the time is the title.
    private func open(_ pause: CheckIn) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Title(store.label(minute: pause.minute), size: 28).foregroundStyle(Color.forest)
                    if isDone(pause) { Text("Done today").font(.plain(15)).foregroundStyle(Color.soft) }
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 8)
                RoundButton(icon: "slider.horizontal.3", label: "Change this pause", look: .flat) { app.sheet = .edit(pause.time) }
            }
            StepIcons(steps: pause.steps)
            MainButton(title: "\(isDone(pause) ? "Again" : "Begin"), \(Wording.minutes(pause.total))") { app.begin(pause.time) }
        }
        .padding(16)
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
