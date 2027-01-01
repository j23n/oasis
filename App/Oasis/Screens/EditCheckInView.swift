import OasisCore
import SwiftUI

/// Changes what is in a pause, how long each step takes, and when it is.
struct EditCheckInView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(OasisStore.self) private var store
    @Environment(Reminders.self) private var reminders
    @Environment(\.dynamicTypeSize) private var typeSize
    @State var time: TimeOfDay
    @State private var choosesSource = Demo.showsSource

    private var pause: CheckIn { store.library.checkIn(time) }

    private func change(_ edit: (inout CheckIn) -> Void) {
        var next = pause
        edit(&next)
        withAnimation(.easeInOut(duration: 0.2)) { store.change { $0.update(next) } }
    }

    var body: some View {
        VStack(spacing: 0) {
            Text("Shape your pauses").font(.plain(17, .semibold)).foregroundStyle(Color.forest)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 22)
                .padding(.bottom, 14)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Segments(label: "Pause", values: TimeOfDay.allCases, title: \.shortTitle, choice: $time)
                    when
                    steps
                    more
                    settings
                }
                .padding(.horizontal, Theme.margin)
                .padding(.bottom, 20)
            }
            MainButton(title: "Done") { dismiss() }
                .padding(.horizontal, Theme.margin)
                .padding(.vertical, 10)
        }
        .sheet(isPresented: $choosesSource) {
            ScriptureSourceView(time: time).page().preferredColorScheme(.light)
        }
    }

    private var when: some View {
        ViewThatFits(in: .horizontal) {
            HStack { name; Spacer(minLength: 8); clock }
            VStack(alignment: .leading, spacing: 4) { name; clock.padding(.leading, -13) }
        }
        .foregroundStyle(Color.cream)
        .padding(.vertical, 14)
        .padding(.leading, 20)
        .padding(.trailing, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.forest, in: .rect(cornerRadius: Theme.corner))
    }

    private var name: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(time.title).font(.display(26)).fixedSize()
            Text(Wording.minutes(pause.total)).font(.plain(15)).foregroundStyle(Color.onForest)
        }
        .accessibilityElement(children: .combine)
    }

    private var clock: some View {
        HStack(spacing: 0) {
            IconButton(icon: "minus", label: "15 minutes earlier") { change { $0.shift(by: -15) } }
            Text(store.label(minute: pause.minute)).font(.plain(17, .semibold)).monospacedDigit().fixedSize()
            IconButton(icon: "plus", label: "15 minutes later") { change { $0.shift(by: 15) } }
        }
    }

    private var steps: some View {
        VStack(spacing: 0) {
            ForEach(pause.steps) { step in
                row(step)
                if step != pause.steps.last { Rule() }
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .padding(.vertical, 4)
        .card()
    }

    /// Large text gets the whole width, with the buttons under it.
    private func row(_ step: Practice) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            HStack(spacing: 8) {
                label(step)
                Spacer(minLength: 0)
            }
            buttons(step)
        }
        .padding(.vertical, 4)
        .frame(minHeight: 62)
    }

    @ViewBuilder private func label(_ step: Practice) -> some View {
        Tile(icon: step.icon, color: step.color)
        VStack(alignment: .leading, spacing: 1) {
            Text(step.title).font(.plain(16, .semibold))
            Text("\(pause.length(of: step)) min").font(.plain(14)).monospacedDigit().foregroundStyle(Color.soft)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement()
        .accessibilityLabel("\(step.title) lasts \(Wording.minutes(pause.length(of: step)))")
    }

    private func buttons(_ step: Practice) -> some View {
        HStack(spacing: 0) {
            IconButton(icon: "minus", label: "Shorter \(step.title)", size: 15) { change { $0.change(step, longer: false) } }
                .disabled(!pause.canChange(step, longer: false))
            IconButton(icon: "plus", label: "Longer \(step.title)", size: 15) { change { $0.change(step, longer: true) } }
                .disabled(!pause.canChange(step, longer: true))
            Group {
                if step != pause.steps.first {
                    IconButton(icon: "arrow.up", label: "Move \(step.title) up", size: 15) { change { $0.moveUp(step) } }
                } else {
                    Color.clear.frame(width: Theme.touch, height: 1)
                }
                if pause.canRemove {
                    IconButton(icon: "xmark", label: "Remove \(step.title)", size: 14) { change { $0.remove(step) } }
                }
            }
            .foregroundStyle(Color.soft)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    @ViewBuilder private var more: some View {
        if !pause.addable.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SmallHeading("Add")
                Flow(spacing: 8, lineSpacing: 8) {
                    ForEach(pause.addable) { step in
                        PracticePill(title: step.title, icon: "plus", color: step.color) { change { $0.add(step) } }
                            .accessibilityLabel("Add \(step.title)")
                    }
                }
            }
            .padding(.horizontal, 6)
        }
    }

    private var settings: some View {
        VStack(spacing: 0) {
            if pause.steps.contains(.scripture) { source }
            SwitchRow(
                title: "Remind me",
                text: pause.reminds && reminders.permission == .denied
                    ? "Notifications are off for Oasis in iOS’s settings." : "A quiet note at this time",
                icon: "bell",
                isOn: Binding { pause.reminds } set: { on in
                    change { $0.reminds = on }
                    if on, reminders.permission == .unknown {
                        Task { await reminders.ask(for: store.library.checkIns) }
                    }
                })
            SwitchRow(
                title: "Read to me", text: "A voice says each step", icon: "speaker.wave.2", isLast: true,
                isOn: Binding { pause.speaks } set: { on in change { $0.speaks = on } })
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 2)
        .card()
    }

    /// Opens the choice between a verse and the plan.
    private var source: some View {
        let plan = store.library.readsPlan(time) ? store.library.plan : nil
        return Button { choosesSource = true } label: {
            HStack(spacing: 12) {
                Tile(icon: "book.closed")
                VStack(alignment: .leading, spacing: 2) {
                    Text("What Scripture reads").font(.plain(16, .semibold))
                    Text(plan.map { "Your plan, \($0.title)" } ?? "A verse for the moment").font(.plain(14)).foregroundStyle(Color.soft)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .medium)).foregroundStyle(Color.soft)
            }
            .padding(.vertical, 8)
            .frame(minHeight: 66)
            .contentShape(.rect)
            .overlay(alignment: .bottom) { Rule() }
        }
        .buttonStyle(Pressed())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
