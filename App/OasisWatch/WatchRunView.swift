import OasisCore
import SwiftUI

/// The steps of a pause, one at a time.
struct WatchRunView: View {
    @Environment(\.scenePhase) private var phase
    let run: WatchRun
    /// True when the last step was finished, false when the person left early.
    let done: (Bool) -> Void

    var body: some View {
        step
            .id(run.session.index)
            .transition(.opacity)
            .animation(.easeInOut(duration: 0.5), value: run.session.index)
            .task {
                await run.tick()
                if !Task.isCancelled { done(true) }
            }
            .onChange(of: phase) { _, phase in if phase == .active { run.enterForeground() } }
            .clock(isOnDark: run.isCalm)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Leave this pause", systemImage: "xmark") { done(false) }
                }
            }
    }

    @ViewBuilder private var step: some View {
        switch run.step {
        case .breathe: BreatheView(run: run, next: next)
        case .silence, .guided: ClockView(run: run, next: next)
        case .gratitude: SpeakView(run: run, title: "What are you thankful for?", next: next)
        case .journaling: SpeakView(run: run, title: run.prompt, next: next)
        case .prayer, .scripture, .learn: WatchPrayerView(run: run, prayers: run.prayers, next: next)
        }
    }

    private func next() { if !run.advance() { done(true) } }
}

/// The dark screen of a step with closed eyes: words, a sun, and the controls under the water. With
/// the wrist down only lines are left.
struct CalmPage<Words: View, Controls: View>: View {
    @Environment(\.isLuminanceReduced) private var isDim
    /// How high the sun is: 1 is just under the words, and at 0 it is down.
    let sun: Double
    /// The sun is only a shimmer behind long words.
    var isFaint = false
    /// A name that is in the sun, which always shows all of it then.
    var name = ""
    @ViewBuilder var words: Words
    @ViewBuilder var controls: Controls
    /// Where the words end on the screen.
    @State private var wordsEnd: CGFloat?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            words.foregroundStyle(isDim ? Color(0xC9BFB0) : .cream).padding(.horizontal, 5)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { wordsEnd = $0 }
            Spacer(minLength: 0)
            if !isDim { controls }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .watchMargins()
        .background { sky }
    }

    private var sky: some View {
        GeometryReader { space in
            let side = space.size.width / 208, base = space.size.height * 0.69
            let room = isFaint ? base : base - (wordsEnd ?? base / 2) - 6 * side
            let radius = name.isEmpty ? 42 * side : max(20, min(47 * side, room / 1.8))
            let top = name.isEmpty ? min(room, radius * 2 + 10 * side) : radius * 1.8
            ZStack(alignment: .topLeading) {
                if isDim {
                    Color(0x0E130D)
                } else {
                    LinearGradient(colors: [.forest, Color(0x465A45), Color(0x5C7055)], startPoint: .top, endPoint: .bottom)
                }
                ZStack {
                    if isDim {
                        Circle().strokeBorder(Color(0xA89C8C), lineWidth: 2)
                    } else {
                        Circle().fill(Color.blush).shadow(color: .blush.opacity(0.35), radius: 17 * side)
                    }
                }
                .opacity(isFaint && !isDim ? 0.16 : 1)
                .frame(width: radius * 2, height: radius * 2)
                .overlay { if !name.isEmpty { SunName(name: name, radius: radius, size: 27 * radius / 47) } }
                .position(x: space.size.width / 2, y: base + radius - sun * top)
                .frame(width: space.size.width, height: base)
                .clipped()
                Rectangle().fill(Color.cream.opacity(isDim ? 0.4 : 0.55)).frame(height: 1).offset(y: base)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Pause and Next, for a step with a clock.
private struct StepControls: View {
    let run: WatchRun
    let next: () -> Void

    var body: some View {
        if run.waits {
            WatchButton(title: "Start", isCalm: true) { run.toggleClock() }
        } else {
            HStack {
                if run.isOver {
                    Color.clear.frame(width: 44, height: 44)
                } else {
                    WatchRound(icon: run.isRunning ? "pause" : "play", label: run.isRunning ? "Pause" : "Continue", look: .glass) {
                        run.toggleClock()
                    }
                }
                Spacer()
                StepDots(session: run.session)
                Spacer()
                WatchRound(
                    icon: run.session.isLast ? "checkmark" : "chevron.right", label: run.session.isLast ? "Finish" : "Next",
                    look: .lit, action: next)
            }
        }
    }
}

private struct StepDots: View {
    let session: Session

    var body: some View {
        HStack(spacing: 4) {
            if session.steps.count > 1 {
                ForEach(session.steps.indices, id: \.self) { index in
                    Capsule().fill(index == session.index ? Color.blush : .cream.opacity(0.35))
                        .frame(width: index == session.index ? 12 : 5, height: 5)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Step \(session.index + 1) of \(session.steps.count), \(session.step.title)")
    }
}

private struct BreatheView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var isDim
    let run: WatchRun
    let next: () -> Void

    var body: some View {
        let isStill = reduceMotion || isDim
        TimelineView(.animation(minimumInterval: 1 / 30, paused: isStill || !run.isRunning || run.isOver)) { _ in
            let clock = run.session.clock
            let breath = Breath(at: min(clock.length, clock.elapsed(at: run.isRunning ? run.liveNow : run.now)))
            CalmPage(sun: isStill ? 0.7 : 0.15 + 0.85 * breath.fullness) {
                WatchTitle(title(breath, isStill: isStill), size: 28)
            } controls: {
                StepControls(run: run, next: next)
            }
        }
    }

    private func title(_ breath: Breath, isStill: Bool) -> String {
        if run.isOver { return "Rest a moment" }
        if !run.isRunning { return "Paused" }
        return isStill ? "In for four, out for six" : breath.isIn ? "Breathe in" : "Breathe out"
    }
}

/// Silence and the guided meditation. The sun goes down as the time goes by.
private struct ClockView: View {
    @Environment(\.isLuminanceReduced) private var isDim
    let run: WatchRun
    let next: () -> Void

    @State private var steps = 0.0

    var body: some View {
        let clock = run.session.clock
        CalmPage(sun: 1 - clock.progress(at: run.now), isFaint: run.step == .guided && !run.waits) {
            if run.step == .guided, !run.waits {
                WatchTitle(run.isOver ? "Rest a moment" : run.guide.lines[run.guideLine], size: 21)
                    .id(run.guideLine)
                    .transition(.opacity)
                    .animation(.easeInOut(duration: 0.8), value: run.guideLine)
            } else {
                Text(isDim ? clock.gentleLabel(at: run.now) : clock.label(at: run.now))
                    .font(.display(40 * WatchTitle.scale)).monospacedDigit()
                    .accessibilityLabel(run.waits ? "Length" : "Time left")
                    .accessibilityValue(Wording.time(clock.left(at: run.now)))
                if run.step == .guided { Text(run.guide.title).font(.plain(15)) }
            }
        } controls: {
            StepControls(run: run, next: next)
        }
        // Before the start, the crown changes the length.
        .focusable(run.waits)
        .digitalCrownRotation($steps, from: -20, through: 20, by: 1, sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
        .onChange(of: Int(steps.rounded())) { old, new in if run.waits, old != new { run.change(longer: new > old) } }
    }
}

/// Gratitude and Journaling, which are spoken on the watch.
private struct SpeakView: View {
    let run: WatchRun
    let title: String
    let next: () -> Void

    var body: some View {
        let recorder = run.recorder
        VStack(alignment: .leading, spacing: 6) {
            WatchTitle(title, size: recorder.state == .recording ? 20 : 24).foregroundStyle(Color.forest).padding(.horizontal, 5)
            switch recorder.state {
            case .recording:
                RecordingControls(recorder: recorder) {
                    run.keepRecording()
                    next()
                }
            case .denied: denied
            case .ready: ready
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .watchMargins()
        .background { Color.cream.ignoresSafeArea() }
    }

    @ViewBuilder private var ready: some View {
        Spacer(minLength: 0)
        WatchButton(title: "Say it", icon: "mic") { Task { await run.recorder.start() } }
        if run.session.time != nil { WatchButton(title: "Just think it", look: .quiet, action: next) }
    }

    @ViewBuilder private var denied: some View {
        Text("Oasis can’t use the microphone. You can allow it in the watch’s settings, under Privacy.")
            .font(.plain(14)).foregroundStyle(Color.soft).padding(.horizontal, 5)
        Spacer(minLength: 0)
        WatchButton(title: run.session.isLast ? "Finish" : "Next", look: .quiet, action: next)
    }
}

/// How loud and how long it is, while someone speaks.
struct RecordingControls: View {
    let recorder: Recorder
    let keep: () -> Void

    @ViewBuilder private var sound: some View {
        HStack(spacing: 1.8) {
            ForEach(Array(recorder.levels.enumerated()), id: \.offset) { _, level in
                Capsule().fill(Color.sage).frame(width: 3, height: 3 + 35 * level)
            }
        }
        .frame(height: 38)
        .animation(.linear(duration: 0.2), value: recorder.levels)
        .accessibilityHidden(true)
        Text(Recording(file: "", seconds: Int(recorder.seconds)).length)
            .font(.plain(17, .semibold)).monospacedDigit().foregroundStyle(Color.ink).fixedSize()
            .accessibilityLabel("Recorded")
            .accessibilityValue(Wording.time(recorder.seconds))
    }

    var body: some View {
        Spacer(minLength: 0)
        // Side by side on a small watch.
        ViewThatFits(in: .vertical) {
            VStack(spacing: 4) { sound }
            HStack(spacing: 8) { sound }
        }
        .frame(maxWidth: .infinity)
        Spacer(minLength: 0)
        HStack(spacing: 6) {
            WatchRound(icon: "xmark", label: "Throw it away", look: .quiet) { recorder.drop() }
            WatchButton(title: "Keep", action: keep)
        }
    }
}
