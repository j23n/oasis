import OasisCore
import SwiftUI

/// The steps of a pause, one at a time. Dark green for closed eyes, paper to read and write.
struct RunView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Bindable var model: RunModel
    /// True when the last step was finished, false when the person left early.
    let done: (Bool) -> Void

    @FocusState private var isWriting: Bool

    private var isCalm: Bool { model.isCalm }
    /// Gratitude is a page of the journal too.
    private var isJournal: Bool { model.step == .gratitude || model.step == .journaling }

    var body: some View {
        VStack(spacing: 0) {
            top
            VStack(spacing: 0) {
                step
                    .id(model.session.index)
                    .transition(.opacity)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                footer
            }
            .background { if isJournal { JournalPaper().transition(.opacity) } }
            .padding(.top, isJournal ? 12 : 0)
        }
        .foregroundStyle(isCalm ? Color.cream : .ink)
        .background { if isCalm { dusk.transition(.opacity) } }
        .animation(.easeInOut(duration: 0.5), value: model.session.index)
        .animation(.easeInOut(duration: 0.5), value: isCalm)
        .onChange(of: model.isRoundOver) { _, isOver in if isOver { advance() } }
        .task {
            await model.tick()
            if !Task.isCancelled { done(true) }
        }
        .onChange(of: phase) { _, phase in
            switch phase {
            case .background: model.leaveForeground()
            case .active: model.enterForeground()
            default: break
            }
        }
        .onChange(of: model.thanks) { model.keepWords() }
        .onChange(of: model.journal) { model.keepWords() }
        .onChange(of: isWriting) { model.isTyping = isWriting }
    }

    private var dusk: some View {
        LinearGradient(colors: [Color(0x334430), Color(0x4A5D47), Color(0x62745A)], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }

    private var top: some View {
        ZStack {
            Text(model.title).font(.plain(17, .semibold)).accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                RoundButton(icon: "xmark", label: "Leave this pause", look: isCalm ? .glass : .raised) { done(false) }
                Spacer()
                if model.step == .breathe {
                    toggle("iphone.radiowaves.left.and.right", "Vibrate with each breath", model.breathsVibrate) { model.toggleBreaths() }
                }
                toggle(model.speaks ? "speaker.wave.2" : "speaker.slash", "Voice", model.speaks) { model.toggleVoice() }
            }
        }
        .padding(.horizontal, Theme.margin)
        .padding(.top, 4)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func toggle(_ icon: String, _ label: String, _ isOn: Bool, action: @escaping () -> Void) -> some View {
        RoundButton(icon: icon, label: label, look: isCalm ? isOn ? .lit : .glass : .raised, action: action)
            .accessibilityValue(isOn ? "On" : "Off")
    }

    @ViewBuilder private var step: some View {
        switch model.step {
        case .breathe: BreatheStep(model: model)
        case .scripture:
            if let plan = model.plan { PlanStep(reading: plan) } else { ScriptureStep(reading: model.reading) }
        case .silence: SilenceStep(model: model)
        case .gratitude: JournalPage(entry: $model.thanks, isFocused: $isWriting)
        case .journaling:
            JournalPage(entry: $model.journal, isFocused: $isWriting, changePrompt: model.anotherJournalPrompt)
        case .prayer: PrayerStep(
                model: model, isWriting: $isWriting, add: { app.sheet = .prayer(.new) },
                keep: { if let person = model.person { app.sheet = .prayer(.keep(person.id)) } })
        case .learn: LearnStep(words: $model.words, verse: model.learning)
        case .guided: GuidedStep(model: model)
        }
    }

    private var footer: some View {
        VStack(spacing: 14) {
            if model.session.steps.count > 1 {
                if !isWriting { progress.padding(.horizontal, Theme.margin) }
            } else if model.step.showsTimeLeft, !model.step.hasClock {
                timeLeft
            }
            if isJournal {
                JournalTools(
                    entry: model.step == .gratitude ? $model.thanks : $model.journal, isFocused: $isWriting, moodPlace: .session,
                    offersDay: model.step == .journaling) { next }
                    .id(model.session.index)
            } else if model.step == .prayer, model.round.page != .anyoneElse {
                prayerButtons.padding(.horizontal, Theme.margin)
            } else {
                next.padding(.horizontal, Theme.margin)
            }
        }
        .padding(.top, 10)
        .padding(.bottom, 10)
    }

    private var next: some View {
        MainButton(title: model.waits ? "Start" : model.session.isLast ? "Finish" : "Next", isCalm: isCalm) {
            if model.waits { return model.toggleClock() }
            advance()
        }
    }

    private func advance() {
        isWriting = false
        if !model.advance() { done(true) }
    }

    @ViewBuilder private var prayerButtons: some View {
        switch model.round.page {
        case .name:
            HStack(spacing: 10) {
                SoftButton(title: "Something changed", isCalm: true) { model.somethingChanged() }
                MainButton(title: model.round.place == model.round.names.count - 1 ? "Amen" : "Next name", isCalm: true) {
                    Task { await model.finishName(isStill: reduceMotion) }
                }
            }
        case .change: SoftButton(title: "Not now") { model.notNow() }
        case .thanks:
            MainButton(title: "Amen") {
                isWriting = false
                model.finishThanks()
            }
        case .anyoneElse: EmptyView()
        }
    }

    /// All that a single step needs. Silence and guided meditation have a clock of their own.
    private var timeLeft: some View {
        Text(model.session.clock.label(at: model.now))
            .font(.plain(17))
            .monospacedDigit()
            .foregroundStyle(isCalm ? Color.cream : .soft)
            .accessibilityLabel("\(Wording.time(model.session.clock.left(at: model.now))) left")
    }

    /// The step of now with its name and time, and a mark for each of the others.
    private var progress: some View {
        let index = model.session.index, others: CGFloat = model.session.steps.count > 5 ? 26 : 40
        return HStack(spacing: 6) {
            ForEach(Array(model.session.steps.enumerated()), id: \.offset) { item, step in
                let isNow = item == index
                HStack(spacing: 5) {
                    Image(systemName: item < index ? "checkmark" : step.icon).font(.system(size: 13, weight: .medium))
                    if isNow {
                        Text(step.showsTimeLeft && !model.waits ? "\(step.title) \(model.session.clock.label(at: model.now))" : step.title)
                            .font(.plain(14, .semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
                .foregroundStyle(isCalm ? isNow ? Color.forest : .cream : isNow ? .white : .forest)
                .padding(.horizontal, isNow ? 12 : 0)
                .frame(maxWidth: isNow ? .infinity : others, minHeight: 36)
                .background(
                    isCalm ? isNow ? Color.blush : .white.opacity(0.14) : isNow ? .sageDeep : .tint, in: Capsule(style: .circular))
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement()
        .accessibilityLabel("Step \(index + 1) of \(model.session.steps.count), \(model.step.title)")
        .accessibilityValue(model.step.showsTimeLeft && !model.waits ? "\(Wording.time(model.session.clock.left(at: model.now))) left" : "")
    }
}
