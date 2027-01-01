import OasisCore
import SwiftUI

/// The words and the sun of a step with closed eyes.
private struct CalmStep<Words: View>: View {
    let model: RunModel
    let sun: Double
    @ViewBuilder var words: Words

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                words
                HStack(spacing: 10) {
                    if model.isStarted, !model.isOver {
                        Button { model.toggleClock() } label: { glass { Text(model.isRunning ? "Pause" : "Continue") } }
                            .buttonStyle(Pressed())
                    }
                    if model.step.hasClock { ambience }
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)
            CalmSun(height: sun)
        }
    }

    private var ambience: some View {
        Menu {
            Picker("Background sound", selection: Binding { model.ambience } set: { model.choose($0) }) {
                ForEach(Ambience.allCases) { Text($0.title).tag($0) }
            }
        } label: {
            glass {
                Text(model.ambience.title)
                Image(systemName: "chevron.down").font(.system(size: 13, weight: .medium))
            }
        }
        .accessibilityLabel("Background sound")
        .accessibilityValue(model.ambience.title)
    }

    private func glass(@ViewBuilder _ content: () -> some View) -> some View {
        HStack(spacing: 8, content: content)
            .font(.plain(16, .semibold))
            .foregroundStyle(Color.cream)
            .padding(.horizontal, 22)
            .frame(minHeight: 48)
            .background(.white.opacity(0.14), in: Capsule(style: .circular))
            .contentShape(.capsule)
    }
}

/// The sun goes down as the time goes by.
private func sunset(_ model: RunModel) -> Double { 80 - 172 * model.session.clock.progress(at: model.now) }

struct BreatheStep: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: RunModel

    var body: some View {
        TimelineView(.animation(paused: reduceMotion || !model.isRunning || model.isOver)) { _ in
            // The sun comes to rest with the last breath.
            let clock = model.session.clock
            let breath = Breath(at: min(clock.length, clock.elapsed(at: model.isRunning ? model.store.now : model.now)))
            CalmStep(model: model, sun: reduceMotion ? 80 : -14 + 146 * breath.fullness) {
                Title(title(breath), size: reduceMotion ? 38 : 48)
                Explanation(hint)
            }
            .onChange(of: breath.isIn) { _, isIn in
                // After the end, a breath would hide that the time is over.
                if model.breathsVibrate, model.isRunning, !clock.isOver(at: model.store.now) { Haptics.breath(isIn: isIn) }
            }
        }
    }

    private func title(_ breath: Breath) -> String {
        if model.isOver { return "Rest a moment" }
        if !model.isRunning { return "Paused" }
        return reduceMotion ? "In for four, out for six" : breath.isIn ? "Breathe in" : "Breathe out"
    }

    private var hint: String {
        if let note = model.note ?? model.ending { return note }
        return reduceMotion ? "Slow breaths, in your own time." : "Follow the sun as it rises and sinks."
    }
}

struct SilenceStep: View {
    let model: RunModel

    var body: some View {
        CalmStep(model: model, sun: sunset(model)) {
            HStack {
                Text(model.session.clock.label(at: model.now))
                    .font(.display(60))
                    .monospacedDigit()
                    .accessibilityLabel("Time left")
                    .accessibilityValue(Wording.time(model.session.clock.left(at: model.now)))
                Spacer()
                LengthButtons(model: model)
            }
            Explanation(model.note ?? model.ending ?? "Be still. When the sun is down, a soft bell rings.")
        }
    }
}

struct GuidedStep: View {
    let model: RunModel

    var body: some View {
        CalmStep(model: model, sun: sunset(model)) {
            Title(model.guide.lines[model.guideLine], size: 32)
                .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
                .id(model.guideLine)
                .transition(.opacity)
                .animation(.easeInOut(duration: 0.8), value: model.guideLine)
            if model.waits {
                HStack {
                    Text(model.session.clock.label(at: model.now)).font(.plain(17)).monospacedDigit()
                    LengthButtons(model: model)
                }
            } else if let note = model.note ?? model.ending {
                Explanation(note)
            }
        }
    }
}

private struct LengthButtons: View {
    let model: RunModel

    var body: some View {
        if model.waits {
            HStack(spacing: 0) {
                IconButton(icon: "minus", label: "Shorter") { model.change(longer: false) }
                    .disabled(!model.session.canChange(longer: false, at: model.now))
                IconButton(icon: "plus", label: "Longer") { model.change(longer: true) }
                    .disabled(!model.session.canChange(longer: true, at: model.now))
            }
        }
    }
}

struct ScriptureStep: View {
    let reading: Content.Reading

    var body: some View {
        let text = Bible.text(reading.passage) ?? ""
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 18) {
                    Title(text, size: text.count > 240 ? 25 : text.count > 90 ? 30 : 37).foregroundStyle(Color.forest)
                    Text(Bible.name(reading.passage)).font(.plain(15, .semibold)).foregroundStyle(Color.goldText)
                }
                .frame(maxWidth: .infinity, minHeight: 264, alignment: .leading)
                .padding(26)
                .card()
                Text(reading.question).font(.plain(18)).lineSpacing(5).padding(.horizontal, 6)
            }
            .padding(.horizontal, Theme.margin)
            .padding(.vertical, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

struct WritingStep: View {
    let title: String
    @Binding var text: String
    var isWriting: FocusState<Bool>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Title(title, size: 29).foregroundStyle(Color.forest)
            Editor(label: title, text: $text, isFocused: isWriting)
        }
        .padding(22)
        .card()
        .padding(.horizontal, Theme.margin)
        .padding(.top, 18)
        .padding(.bottom, 8)
    }
}

struct PrayerStep: View {
    @Binding var name: String
    var isWriting: FocusState<Bool>.Binding
    let prayers: [PrayerFor]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Title("Who is on your mind?", size: 30).foregroundStyle(Color.forest)
                Explanation("Say their name, and ask one good thing for them.")
                let open = prayers.filter { !$0.answered }
                if !open.isEmpty {
                    Flow(spacing: 8, lineSpacing: 8) {
                        ForEach(open) {
                            Text($0.name).font(.plain(16)).padding(.horizontal, 16).frame(minHeight: 40)
                                .background(Color.cream, in: Capsule(style: .circular))
                        }
                    }
                }
                TextField("Add someone to your list", text: $name, prompt: Text("Add someone to your list").foregroundStyle(Color(0x6B6552)))
                    .font(.plain(17))
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .focused(isWriting)
                    .submitLabel(.done)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 50)
                    .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.rule) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(22)
            .card()
            .padding(.horizontal, Theme.margin)
            .padding(.vertical, 18)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

struct LearnStep: View {
    @Binding var words: HiddenWords
    let verse: VerseRef

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                LearningCard(words: $words, verse: verse)
                LevelPicker(words: $words)
            }
            .padding(.horizontal, Theme.margin)
            .padding(.vertical, 18)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

/// A verse with gaps. A tap shows the word.
struct LearningCard: View {
    @Binding var words: HiddenWords
    let verse: VerseRef

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(Bible.name(verse)).font(.plain(15, .semibold)).foregroundStyle(Color.goldText)
            Flow(spacing: 8, lineSpacing: 0) {
                ForEach(Array(words.words.enumerated()), id: \.offset) { index, word in
                    if words.hides(index) {
                        Button { words.show(index) } label: {
                            Text(word).font(.display(size)).opacity(0)
                                .background(Color.sage.opacity(0.24), in: .rect(cornerRadius: 9))
                                .overlay(alignment: .bottom) { Capsule().fill(Color.sage).frame(height: 2) }
                                .frame(minWidth: 24, minHeight: Theme.touch)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Hidden word")
                        .accessibilityHint("Shows the word")
                    } else {
                        Text(word).font(.display(size)).frame(minHeight: Theme.touch)
                            .accessibilityLabel(phrase(at: index))
                            .accessibilityHidden(index > 0 && !words.hides(index - 1))
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 204, alignment: .topLeading)
        .padding(20)
        .card()
    }

    /// The words from here to the next gap. VoiceOver says them together, at the first of them.
    private func phrase(at index: Int) -> String {
        words.words.indices.dropFirst(index).prefix { !words.hides($0) }.map { words.words[$0] }.joined(separator: " ")
    }

    private var size: CGFloat { words.words.count > 30 ? 21 : words.words.count > 14 ? 24 : 28 }
}

struct LevelPicker: View {
    @Binding var words: HiddenWords

    var body: some View {
        VStack(spacing: 10) {
            Segments(
                label: "How much is hidden", values: HiddenWords.Level.allCases, title: \.title, isDark: true, choice: $words.level)
            Text(hint).font(.plain(15)).foregroundStyle(Color.soft).multilineTextAlignment(.center)
        }
    }

    private var hint: String {
        switch words.level {
        case .read: "Read it aloud, twice."
        case .hints: "Say it aloud. Tap a gap to see the word."
        case .almost: "Half of it is yours already."
        case .recall: "The whole verse, from memory."
        }
    }
}

/// Numbers in words that read well and that VoiceOver says right.
enum Wording {
    static func minutes(_ count: Int) -> String { count == 1 ? "1 minute" : "\(count) minutes" }

    /// "today", "tomorrow" or "in 3 days"
    static func day(_ day: Day, in store: OasisStore) -> String {
        let days = day.number(in: store.calendar) - store.today.number(in: store.calendar)
        return days <= 0 ? "today" : days == 1 ? "tomorrow" : "in \(days) days"
    }

    static func time(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds.rounded(.up)).formatted(.units(allowed: [.minutes, .seconds], width: .wide))
    }
}
