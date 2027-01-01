import OasisCore
import SwiftUI

/// The plan: what comes next, its chapters, and the way to another plan.
struct PlanView: View {
    enum Page { case plan, choose, books }

    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @State var page = Page.plan
    /// The plan ends when the sheet is gone, so that it doesn't change on the way down.
    @State private var stops = false

    private var library: Library { store.library }
    private var minutes: Int { library.planMinutes(for: app.time) }

    var body: some View {
        Group {
            switch page {
            case .plan:
                if let plan = library.plan, let next = library.planNext {
                    reading(plan, next)
                } else if let plan = library.plan {
                    FinishedPlanView(plan: plan, minutes: minutes)
                } else {
                    choose(back: nil)
                }
            case .choose: choose(back: library.plan == nil ? nil : { page = .plan })
            case .books:
                BookPicker(books: library.plan?.books ?? [], place: library.planNext ?? library.place, back: { page = .plan }) { place in
                    store.change { $0.goOn(from: place) }
                    page = .plan
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: page)
        .onDisappear { if stops { store.change { $0.stopPlan() } } }
    }

    private func choose(back: (() -> Void)?) -> some View {
        ChoosePlanView(minutes: minutes, back: back) { plan in
            store.change { $0.choose(plan) }
            page = .plan
        }
    }

    private func reading(_ plan: Plan, _ next: VerseRef) -> some View {
        SheetPage(title: "Reading \(plan.name)") {
            PlanCard(isOnPage: true)
            pauses
            chapters(plan, next)
            following
            Flow(spacing: 26) {
                LinkButton(title: "Change plan") { page = .choose }
                LinkButton(title: "No plan for now", color: .soft) {
                    stops = true
                    dismiss()
                }
            }
            .padding(.horizontal, 6)
        }
    }

    /// The pauses with Scripture, each of which can read this plan.
    @ViewBuilder private var pauses: some View {
        let pauses = library.ordered.filter { $0.steps.contains(.scripture) }
        if !pauses.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SmallHeading("Read it in a pause").padding(.horizontal, 6)
                VStack(spacing: 0) {
                    ForEach(pauses) { pause in
                        SwitchRow(
                            title: pause.time.title, text: store.label(minute: pause.minute), icon: pause.time.icon,
                            isLast: pause.time == pauses.last?.time,
                            isOn: Binding { pause.followsPlan } set: { isOn in
                                var pause = pause
                                pause.followsPlan = isOn
                                store.change { $0.update(pause) }
                            })
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
                .card()
            }
        }
    }

    private func chapters(_ plan: Plan, _ next: VerseRef) -> some View {
        let book = Bible.book(next.book), isOneBook = plan.books.count == 1
        let now = plan.index(of: next) ?? 0
        // Where each chapter of this book stands in the plan.
        let places = Dictionary(uniqueKeysWithValues: plan.chapters.enumerated().filter { $0.element.book == next.book }.map {
            ($0.element.chapter, $0.offset)
        })
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    SmallHeading(isOneBook ? "Chapters" : "Chapters in \(book?.name ?? "")")
                    Text("Tap one to go on from there.").font(.plain(14)).foregroundStyle(Color.soft)
                }
                Spacer(minLength: 8)
                if !isOneBook { LinkButton(title: "Other books") { page = .books } }
            }
            .padding(.horizontal, 6)
            ChapterGrid(chapters: places.keys.sorted(), name: book?.chapterName ?? "") { chapter in
                let place = places[chapter] ?? 0
                return place < now ? .tinted : place == now ? .outlined : .plain
            } choose: { chapter in
                store.change { $0.goOn(from: VerseRef(next.book, chapter, 1)) }
            }
        }
    }

    @ViewBuilder private var following: some View {
        let readings = Array(library.planReadings(3, minutes: minutes).dropFirst())
        if !readings.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(readings.enumerated()), id: \.offset) { index, reading in
                    if index > 0 { Rule() }
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(reading.title).font(.display(21)).foregroundStyle(Color.forest)
                            Text(Bible.name(reading.passage)).font(.plain(14)).foregroundStyle(Color.soft)
                        }
                        Spacer(minLength: 8)
                        Text(index == 0 ? "After that" : "Then").font(.plain(14)).foregroundStyle(Color.soft)
                    }
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 18)
            .card()
        }
    }
}

/// Every plan. None has dates.
struct ChoosePlanView: View {
    @Environment(OasisStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize
    /// How long a reading is, to count them.
    let minutes: Int
    let back: (() -> Void)?
    let choose: (Plan) -> Void
    @State private var counts: [String: Int] = [:]
    @State private var showsBooks = false

    var body: some View {
        SheetPage(title: "Choose a plan", back: back) {
            Explanation("There are no dates, so you can’t fall behind. Your place is kept if you switch.").padding(.horizontal, 6)
            section("Good places to start", Plan.short)
            section("For the long way", Plan.long)
            VStack(spacing: 0) {
                Button { withAnimation(.easeInOut(duration: 0.2)) { showsBooks.toggle() } } label: {
                    HStack(spacing: 12) {
                        words("Any book", "All 66, each on its own")
                        Image(systemName: showsBooks ? "chevron.up" : "chevron.down")
                            .font(.system(size: 14, weight: .medium)).foregroundStyle(Color.soft)
                    }
                    .modifier(Row())
                }
                .buttonStyle(Pressed())
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityValue(showsBooks ? "Open" : "Closed")
                if showsBooks {
                    ForEach(Bible.books.compactMap { Plan(book: $0.id) }) { plan in
                        Rule()
                        row(plan)
                    }
                }
            }
            .card()
            Text("Counted with \(Wording.minutes(minutes)) for Scripture.").font(.plain(14)).foregroundStyle(Color.soft)
                .padding(.horizontal, 6)
        }
        .task(id: minutes) {
            let minutes = minutes
            let found = await Task.detached { Plan.counts(minutes: minutes) }.value
            if !Task.isCancelled { counts = found }
        }
    }

    private func section(_ title: String, _ plans: [Plan]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SmallHeading(title).padding(.horizontal, 6)
            VStack(spacing: 0) {
                ForEach(plans) { plan in
                    if plan.id != plans.first?.id { Rule() }
                    row(plan)
                }
            }
            .card()
        }
    }

    private func row(_ plan: Plan) -> some View {
        let isHere = plan.id == store.library.plan?.id && store.library.planNext != nil
        // Next to large words there is no room for the note, and "Testament" would break.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 12))
        return Button { choose(plan) } label: {
            layout {
                words(plan.title, plan.about)
                Text(isHere ? "You’re here" : note(plan))
                    .font(.plain(14, isHere ? .semibold : .regular))
                    .foregroundStyle(isHere ? Color.sageDeep : .soft)
                    .multilineTextAlignment(.trailing)
            }
            .modifier(Row())
        }
        .buttonStyle(Pressed())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isHere ? [.isButton, .isSelected] : .isButton)
    }

    /// The place that was kept, or how many readings there are.
    private func note(_ plan: Plan) -> String {
        if let next = store.library.planPlaces[plan.id]?.next, next != plan.start { return "Kept at \(Bible.name(next))" }
        let count = plan.books.reduce(0) { $0 + (counts[$1.id] ?? 0) }
        return count == 0 ? "" : count == 1 ? "1 reading" : "\(count.formatted()) readings"
    }

    private func words(_ title: String, _ about: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.display(23)).foregroundStyle(Color.forest)
            Text(about).font(.plain(14)).foregroundStyle(Color.soft)
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private struct Row: ViewModifier {
        func body(content: Self.Content) -> some View {
            content.padding(.horizontal, 18).padding(.vertical, 10).frame(minHeight: 66).contentShape(.rect)
        }
    }
}

/// What a pause's Scripture reads: a verse for the day, or the plan.
struct ScriptureSourceView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(OasisStore.self) private var store
    let time: TimeOfDay
    @State private var choosesPlan = false

    private var library: Library { store.library }
    private var minutes: Int { library.checkIn(time).length(of: .scripture) }

    var body: some View {
        if choosesPlan {
            ChoosePlanView(minutes: minutes, back: { choosesPlan = false }) { plan in
                store.change { $0.choose(plan) }
                follow(true)
                choosesPlan = false
            }
        } else {
            VStack(spacing: 0) {
                SheetPage(title: "What Scripture reads") {
                    let follows = library.readsPlan(time)
                    ChoiceCard(
                        title: "A verse for the moment", text: "A short verse, new every day.", isOn: !follows
                    ) { follow(false) }
                    if let plan = library.plan, let next = library.planReadings(1, minutes: minutes).first {
                        ChoiceCard(title: "Your plan, \(plan.title)", text: "Next is \(Bible.name(next.passage))", isOn: follows) { follow(true) }
                        LinkButton(title: "Choose another plan") { choosesPlan = true }.padding(.horizontal, 6)
                    } else {
                        ChoiceCard(
                            title: "A reading plan", text: "A book of the Bible or more, a little at a time. No dates.", isOn: false
                        ) { choosesPlan = true }
                    }
                }
                MainButton(title: "Done") { dismiss() }
                    .padding(.horizontal, Theme.margin)
                    .padding(.vertical, 10)
            }
        }
    }

    private func follow(_ follows: Bool) {
        var pause = library.checkIn(time)
        pause.followsPlan = follows
        withAnimation(.easeInOut(duration: 0.2)) { store.change { $0.update(pause) } }
    }
}

/// The end of a plan, and what could come next.
struct FinishedPlanView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    let plan: Plan
    let minutes: Int
    /// A plan's `id`, or nothing for no plan.
    @State private var choice: String?
    @State private var counts: [String: Int] = [:]
    /// The plan ends when the sheet is gone, so that it doesn't change on the way down.
    @State private var stops = false

    init(plan: Plan, minutes: Int) {
        self.plan = plan
        self.minutes = minutes
        _choice = State(initialValue: plan.suggestions.first?.id)
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetPage(title: "You have read \(plan.name)") {
                Explanation(ending).padding(.horizontal, 6)
                OasisScene(
                    time: app.time,
                    visits: Dictionary(uniqueKeysWithValues: TimeOfDay.allCases.map { ($0, store.library.visits(to: $0)) }))
                    .frame(height: 202)
                    .clipShape(.rect(cornerRadius: Theme.corner))
                SmallHeading("What would you like next?").padding(.horizontal, 6)
                ForEach(plan.suggestions) { next in
                    ChoiceCard(title: next.title, text: text(next), isOn: choice == next.id) { choice = next.id }
                }
                ChoiceCard(title: "No plan for now", text: "Scripture goes back to a verse for the moment.", isOn: choice == nil) {
                    choice = nil
                }
            }
            MainButton(title: chosen.map { "Go on with \($0.name)" } ?? "Done") {
                if let chosen {
                    store.change { $0.choose(chosen) }
                } else {
                    stops = true
                    dismiss()
                }
            }
            .padding(.horizontal, Theme.margin)
            .padding(.vertical, 10)
        }
        .onDisappear { if stops { store.change { $0.stopPlan() } } }
        .task {
            let minutes = minutes
            counts = await Task.detached { Plan.counts(minutes: minutes) }.value
        }
    }

    private var chosen: Plan? { plan.suggestions.first { $0.id == choice } }

    private var ending: String {
        let count = plan.chapters.count
        guard count > 1 else { return "In your own time." }
        let number = count > 20 ? count.formatted() : NumberFormatter.localizedString(from: count as NSNumber, number: .spellOut)
        return "All \(number) \(plan.id == "PSA" ? "psalms" : "chapters"), in your own time."
    }

    private func text(_ plan: Plan) -> String {
        plan.about + "." + (counts[plan.id].map { " \($0) readings." } ?? "")
    }
}
