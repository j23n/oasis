import OasisCore
import SwiftUI

/// Changes what is in a check-in, how long each step takes, and when it is.
struct EditCheckInView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(OasisStore.self) private var store
    @Environment(Reminders.self) private var reminders
    @Environment(\.theme) private var theme
    let time: TimeOfDay
    @State var open: Practice?

    private var checkIn: CheckIn { store.library.checkIn(time) }

    private func change(_ edit: (inout CheckIn) -> Void) {
        var next = checkIn
        edit(&next)
        withAnimation(.easeInOut(duration: 0.2)) { store.change { $0.update(next) } }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    heading
                    steps
                    more
                    settings
                }
                .padding(.horizontal, Theme.margin)
                .padding(.top, 30)
                .padding(.bottom, 16)
            }
            Rule(isHorizon: true)
            PillButton(title: "Done") { dismiss() }
                .padding(.horizontal, Theme.margin)
                .padding(.vertical, 16)
        }
    }

    private var heading: some View {
        ViewThatFits(in: .horizontal) {
            HStack { Title(time.title, size: 56).lineLimit(1); Spacer(minLength: 8); when }
            VStack(alignment: .leading, spacing: 4) { Title(time.title, size: 56); when.padding(.leading, -13) }
        }
    }

    private var when: some View {
        HStack(spacing: 0) {
            IconButton(icon: "minus", label: "15 minutes earlier") { change { $0.shift(by: -15) } }
            Text(store.label(minute: checkIn.minute)).font(.plain(20, .medium)).monospacedDigit().fixedSize()
            IconButton(icon: "plus", label: "15 minutes later") { change { $0.shift(by: 15) } }
        }
        .padding(.trailing, -13)
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                SmallHeading("Steps")
                Spacer()
                Text(Wording.minutes(checkIn.total)).font(.plain(15))
            }
            .padding(.bottom, 8)
            Rule()
            ForEach(checkIn.steps) { step in
                VStack(spacing: 0) {
                    row(step)
                    if open == step { length(of: step) }
                    Rule()
                }
            }
        }
    }

    private func row(_ step: Practice) -> some View {
        HStack(spacing: 4) {
            Text(step.title).font(.display(24)).frame(maxWidth: .infinity, alignment: .leading)
            LinkButton(title: "\(checkIn.length(of: step)) min") {
                withAnimation(.easeInOut(duration: 0.2)) { open = open == step ? nil : step }
            }
            .accessibilityLabel("\(step.title) lasts \(Wording.minutes(checkIn.length(of: step)))")
            .accessibilityHint("Changes how long it takes")
            HStack(spacing: 0) {
                if step != checkIn.steps.first {
                    IconButton(icon: "arrow.up", label: "Move \(step.title) up", size: 16) { change { $0.moveUp(step) } }
                }
                if checkIn.canRemove {
                    IconButton(icon: "xmark", label: "Remove \(step.title)", size: 16) { change { $0.remove(step) } }
                }
            }
            .padding(.trailing, -13)
        }
        .frame(minHeight: 54)
    }

    private func length(of step: Practice) -> some View {
        HStack(spacing: 0) {
            Text("How long").font(.plain(16))
            Spacer()
            IconButton(icon: "minus", label: "Shorter") { change { $0.change(step, longer: false) } }
                .disabled(!checkIn.canChange(step, longer: false))
            Text(Wording.minutes(checkIn.length(of: step))).font(.plain(17, .medium)).monospacedDigit().frame(minWidth: 86)
            IconButton(icon: "plus", label: "Longer") { change { $0.change(step, longer: true) } }
                .disabled(!checkIn.canChange(step, longer: true))
        }
        .padding(.trailing, -13)
        .padding(.bottom, 6)
    }

    @ViewBuilder private var more: some View {
        if !checkIn.addable.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                SmallHeading("Add")
                Flow(spacing: 22) {
                    ForEach(checkIn.addable) { step in
                        Button { change { $0.add(step) } } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "plus").font(.system(size: 13, weight: .light))
                                Text(step.title).font(.plain(17))
                            }
                            .frame(minHeight: Theme.touch)
                            .contentShape(.rect)
                        }
                        .buttonStyle(Pressed())
                        .accessibilityLabel("Add \(step.title)")
                    }
                }
            }
        }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rule()
            Toggle("Remind me", isOn: Binding { checkIn.reminds } set: { on in
                change { $0.reminds = on }
                if on, reminders.permission == .unknown {
                    Task { await reminders.ask(for: store.library.checkIns) }
                }
            })
            .tint(theme.accent)
            .padding(.trailing, 2)
            .frame(minHeight: 58)
            if checkIn.reminds, reminders.permission == .denied {
                Text("Notifications are off for Oasis in iOS’s settings.").font(.plain(15)).padding(.bottom, 12)
            }
            Rule()
            HStack {
                Text("Guide me with")
                Spacer()
                Choices(
                    label: "Guide me with", values: Guiding.allCases, title: \.title,
                    choice: Binding { checkIn.speaks ? .voice : .text } set: { guiding in change { $0.speaks = guiding == .voice } })
            }
            .frame(minHeight: 58)
            Rule()
        }
        .font(.plain(17))
    }

    private enum Guiding: String, CaseIterable, Identifiable {
        case voice, text
        var id: Self { self }
        var title: String { rawValue.capitalized }
    }
}
