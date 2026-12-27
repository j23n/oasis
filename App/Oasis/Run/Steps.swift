import OasisCore
import SwiftUI

/// The sun over the water, big, in the middle.
struct BigSky: View {
    /// How high the sun's middle is, in the units of the mockup.
    let height: Double
    var water: CGFloat = 48
    /// How much room the mockup has above the horizon.
    var room: Double = 250

    var body: some View {
        GeometryReader { space in
            let scale = max(0.3, min(space.size.width / 390, (space.size.height - water - 1) / room))
            Sky(x: space.size.width / 2, height: height * scale, radius: 104 * scale, water: water) {}
        }
    }
}

struct Explanation: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.plain(18)).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
    }
}

struct BreatheStep: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: RunModel

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { _ in
            let breath = Breath(at: model.session.clock.elapsed(at: model.store.now))
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    Title(reduceMotion ? "In for four, out for six" : breath.isIn ? "Breathe in" : "Breathe out", size: reduceMotion ? 44 : 56)
                    Explanation(explanation)
                }
                .padding(.horizontal, Theme.margin)
                .padding(.top, 16)
                BigSky(height: reduceMotion ? 140 : -20 + 160 * breath.fullness, water: 90)
            }
            .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: breath.isIn)
        }
    }

    private var explanation: String {
        let minutes = Wording.minutes(model.session.minutes)
        if model.isOver { return "That was \(minutes). Carry on when you are ready." }
        return reduceMotion ? "Slow breaths for \(minutes)." : "Slow breaths for \(minutes). Follow the sun as it rises and sinks."
    }
}

struct ScriptureStep: View {
    let reading: Content.Reading

    var body: some View {
        let text = Bible.text(reading.passage) ?? ""
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Title(text, size: text.count > 240 ? 28 : text.count > 90 ? 36 : 48)
                    Text(Bible.name(reading.passage)).font(.plain(16, .medium))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            Rule()
            Explanation(reading.question).padding(.vertical, 20)
        }
        .padding(.horizontal, Theme.margin)
    }
}

struct SilenceStep: View {
    let model: RunModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(model.session.clock.label(at: model.now))
                        .font(.display(68))
                        .monospacedDigit()
                        .accessibilityLabel("Time left")
                        .accessibilityValue(Wording.time(model.session.clock.left(at: model.now)))
                    Spacer()
                    if !model.isStarted { LengthButtons(model: model) }
                }
                Explanation(
                    model.isOver
                        ? "The sun is down. Take all the time you need."
                        : "Nothing to say and nothing to solve. When the sun is down, a soft bell will ring.")
                ClockControls(model: model)
            }
            .padding(.horizontal, Theme.margin)
            .padding(.top, 8)
            Sunset(model: model)
        }
    }
}

struct GuidedStep: View {
    let model: RunModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 18) {
                Title(model.guide.lines[model.guideLine], size: 38)
                    .frame(maxWidth: .infinity, minHeight: 170, alignment: .topLeading)
                    .id(model.guideLine)
                    .transition(.opacity)
                HStack {
                    Text(model.session.clock.label(at: model.now))
                        .font(.plain(17))
                        .monospacedDigit()
                        .accessibilityLabel("Time left")
                        .accessibilityValue(Wording.time(model.session.clock.left(at: model.now)))
                    if !model.isStarted { LengthButtons(model: model) }
                }
                .frame(minHeight: Theme.touch)
                ClockControls(model: model)
            }
            .animation(.easeInOut(duration: 0.8), value: model.guideLine)
            .padding(.horizontal, Theme.margin)
            .padding(.top, 14)
            Sunset(model: model)
        }
    }
}

/// The sun goes down as the time goes by.
private struct Sunset: View {
    let model: RunModel

    var body: some View {
        BigSky(height: 100 - 210 * model.session.clock.progress(at: model.now), room: 210)
    }
}

private struct LengthButtons: View {
    let model: RunModel

    var body: some View {
        HStack(spacing: 0) {
            IconButton(icon: "minus", label: "Shorter") { model.change(longer: false) }
                .disabled(!model.session.canChange(longer: false, at: model.now))
            IconButton(icon: "plus", label: "Longer") { model.change(longer: true) }
                .disabled(!model.session.canChange(longer: true, at: model.now))
        }
        .padding(.trailing, -13)
    }
}

private struct ClockControls: View {
    let model: RunModel

    var body: some View {
        Flow(spacing: 24) {
            if !model.isOver {
                OutlineButton(title: model.session.clock.isRunning ? "Pause" : model.isStarted ? "Resume" : "Start") { model.toggleClock() }
            }
            Choices(
                label: "Background sound", values: Ambience.allCases, title: \.title,
                choice: Binding { model.ambience } set: { model.choose($0) })
        }
    }
}

struct WritingStep: View {
    let title: String
    let hint: String
    @Binding var text: String
    @Binding var isWriting: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Title(title, size: isWriting ? 32 : 44)
            if !isWriting { Text(hint).font(.plain(17)) }
            LinedEditor(text: $text, label: title, isFocused: $isWriting)
        }
        .padding(.horizontal, Theme.margin)
        .padding(.top, 14)
        .padding(.bottom, 10)
        .animation(.easeInOut(duration: 0.2), value: isWriting)
    }
}

struct PrayerStep: View {
    @Binding var name: String
    @Binding var isWriting: Bool
    let prayers: [PrayerFor]
    @FocusState private var isFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Title("Who is on your mind?")
                Explanation("Say their name, and ask one good thing for them.")
                VStack(alignment: .leading, spacing: 4) {
                    Text("Add them to your prayer list").font(.plain(16, .medium)).accessibilityHidden(true)
                    TextField("", text: $name)
                        .font(.display(28))
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .focused($isFocused)
                        .submitLabel(.done)
                        .frame(minHeight: 52)
                        .accessibilityLabel("Add them to your prayer list")
                    Rule(isHorizon: true)
                }
                .padding(.top, 18)
                let open = prayers.filter { !$0.answered }
                if !open.isEmpty {
                    SmallHeading("Already on it").padding(.top, 14)
                    Flow(spacing: 22, lineSpacing: 4) {
                        ForEach(open) { Text($0.name).font(.display(24)) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.margin)
            .padding(.vertical, 14)
        }
        .scrollBounceBehavior(.basedOnSize)
        .onChange(of: isFocused) { isWriting = isFocused }
    }
}

struct LearnStep: View {
    @Binding var words: HiddenWords
    let verse: VerseRef

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Flow(spacing: 9, lineSpacing: 2) {
                        ForEach(Array(words.words.enumerated()), id: \.offset) { index, word in
                            if words.hides(index) {
                                Button { words.show(index) } label: {
                                    Text(word).font(.display(size)).opacity(0)
                                        .overlay(alignment: .bottom) { Color.ink.frame(height: 1.5) }
                                        .frame(minHeight: Theme.touch)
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
                    Text(Bible.name(verse)).font(.plain(16, .medium))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 16)
            }
            .scrollBounceBehavior(.basedOnSize)
            Rule()
            VStack(alignment: .leading, spacing: 2) {
                Explanation(words.canHideMore ? "Say it aloud. Tap a gap if you need the word." : "The whole verse, from memory.")
                Flow(spacing: 26) {
                    if words.canHideMore { LinkButton(title: "Hide more words") { words.hideMore() } }
                    LinkButton(title: "Show all") { words.showAll() }
                }
            }
            .padding(.vertical, 14)
        }
        .padding(.horizontal, Theme.margin)
    }

    /// The words from here to the next gap. VoiceOver says them together, at the first of them.
    private func phrase(at index: Int) -> String {
        words.words.indices.dropFirst(index).prefix { !words.hides($0) }.map { words.words[$0] }.joined(separator: " ")
    }

    private var size: CGFloat { words.words.count > 30 ? 26 : words.words.count > 14 ? 32 : 42 }
}

/// Numbers in words that read well and that VoiceOver says right.
enum Wording {
    static func minutes(_ count: Int) -> String { count == 1 ? "1 minute" : "\(count) minutes" }

    static func time(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds.rounded(.up)).formatted(.units(allowed: [.minutes, .seconds], width: .wide))
    }
}
