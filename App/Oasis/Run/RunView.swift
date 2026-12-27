import OasisCore
import SwiftUI

/// The steps of a check-in, one at a time. The horizon stays, and the words above it change.
struct RunView: View {
    @Environment(\.scenePhase) private var phase
    @Bindable var model: RunModel
    /// True when the last step was finished, false when the person left early.
    let done: (Bool) -> Void

    @State private var isWriting = false

    var body: some View {
        VStack(spacing: 0) {
            top
            step
                .id(model.session.index)
                .transition(.opacity)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            if !showsSky { Rule(isHorizon: true) }
            footer
        }
        .animation(.easeInOut(duration: 0.35), value: model.session.index)
        .task { await model.tick() }
        .onChange(of: phase) { _, phase in
            switch phase {
            case .background: model.leaveForeground()
            case .active: model.enterForeground()
            default: break
            }
        }
        .onChange(of: model.thanks) { model.keepWords() }
        .onChange(of: model.pages) { model.keepWords() }
    }

    private var showsSky: Bool { model.step == .breathe || model.step.hasClock }

    private var top: some View {
        HStack {
            IconButton(icon: "xmark", label: "Leave") { done(false) }
            Spacer()
            HStack(spacing: 10) {
                Text(model.title).font(.plain(16, .medium))
                if !model.step.hasClock {
                    Text(model.session.clock.gentleLabel(at: model.now)).font(.plain(16))
                }
            }
            .accessibilityElement(children: .combine)
            Spacer()
            IconButton(icon: model.speaks ? "speaker.wave.2" : "speaker.slash", label: "Voice") { model.toggleVoice() }
                .accessibilityValue(model.speaks ? "On" : "Off")
        }
        .padding(.horizontal, 15)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    @ViewBuilder private var step: some View {
        switch model.step {
        case .breathe: BreatheStep(model: model)
        case .scripture: ScriptureStep(reading: model.reading)
        case .silence: SilenceStep(model: model)
        case .gratitude:
            WritingStep(title: "What are you thankful for?", hint: "One small thing is enough.", text: $model.thanks, isWriting: $isWriting)
        case .journaling:
            WritingStep(title: model.prompt, hint: "As much or as little as you like.", text: $model.pages, isWriting: $isWriting)
        case .prayer: PrayerStep(name: $model.person, isWriting: $isWriting, prayers: model.store.library.prayers)
        case .learn: LearnStep(words: $model.words, verse: model.learning)
        case .guided: GuidedStep(model: model)
        }
    }

    private var footer: some View {
        VStack(spacing: 20) {
            if model.session.steps.count > 1, !isWriting { progress }
            PillButton(title: model.session.isLast ? "Finish" : "Next") {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                isWriting = false
                if !model.advance() { done(true) }
            }
        }
        .padding(.horizontal, Theme.margin)
        .padding(.top, isWriting ? 10 : 16)
        .padding(.bottom, 10)
    }

    private var progress: some View {
        let count = model.session.steps.count, index = model.session.index
        return HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { item in
                Capsule().fill(item <= index ? Color.ink : .rule).frame(height: 2)
            }
            Text("\(index + 1) of \(count)").font(.plain(15)).padding(.leading, 8).fixedSize()
        }
        .accessibilityElement()
        .accessibilityLabel("Step \(index + 1) of \(count)")
    }
}
