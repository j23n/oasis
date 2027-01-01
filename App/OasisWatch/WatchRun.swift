import Foundation
import OasisCore
import Observation
import WatchKit

/// A pause, or one practice, while someone does it on the watch.
@Observable
final class WatchRun: Identifiable {
    let id = UUID()
    private(set) var session: Session
    /// The day that it started on and counts for, even when the next one begins on the way.
    let day: Day
    let guide: Content.Guide
    /// The question that Journaling asks.
    let prompt: String
    /// Moves forward a few times a second.
    private(set) var now: Date
    let recorder: Recorder
    let prayers: WatchPrayers
    /// The last entry that was spoken on the way, for the mood afterwards.
    private(set) var entry: OasisCore.Entry?

    @ObservationIgnored private let store: OasisStore
    @ObservationIgnored private let phone: PhoneLink
    @ObservationIgnored private let runtime: Runtime?
    @ObservationIgnored private var quiet = QuietTime()
    @ObservationIgnored private var hasRung = false
    @ObservationIgnored private var isAway = false
    @ObservationIgnored private var lastBreath: Bool?
    @ObservationIgnored private var lastLine: Int?

    init(session: Session, look: TimeOfDay, store: OasisStore, people: OasisStore, phone: PhoneLink, isDemo: Bool) {
        self.session = session
        self.store = store
        self.phone = phone
        now = store.now
        day = store.today
        guide = Content.guide(for: look)
        prompt = Content.prompt(store.library.prompt)
        recorder = Recorder(isDemo: isDemo)
        prayers = WatchPrayers(people: people, phone: phone, day: store.today)
        // The system would open the app again between two pictures.
        runtime = isDemo ? nil : Runtime()
        runtime?.left = { [weak self] in self?.leave() }
    }

    var step: Practice { session.step }
    var isRunning: Bool { session.clock.isRunning }
    /// Dark for closed eyes, paper to read and choose.
    var isCalm: Bool { step == .prayer ? prayers.isCalm : step.isCalm }
    var isOver: Bool { session.clock.isOver(at: now) }
    /// The step waits for Start.
    var waits: Bool { step.hasClock && !isRunning && session.clock.elapsed(at: now) == 0 }
    var guideLine: Int { guide.line(at: session.clock.progress(at: now)) }
    var liveNow: Date { store.now }

    func begin() {
        runtime?.start()
        enterStep()
    }

    private func enterStep() {
        now = store.now
        hasRung = false
        lastBreath = nil
        lastLine = nil
        if step == .prayer { prayers.begin() }
        guard isRunning else { return }
        quiet.start(at: now)
        feel(.start)
    }

    /// Goes to the next step. After the last one it is false.
    func advance() -> Bool {
        now = store.now
        recorder.drop()
        quiet.stop(at: now)
        guard !session.isLast else {
            if !hasRung { feel(.success) }
            return false
        }
        session.advance(at: now)
        enterStep()
        return true
    }

    func toggleClock() {
        now = store.now
        if isRunning {
            session.clock.pause(at: now)
            quiet.stop(at: now)
        } else {
            session.clock.start(at: now)
            quiet.start(at: now)
            lastBreath = nil
            feel(.start)
        }
    }

    func change(longer: Bool) { session.change(longer: longer, at: store.now) }

    /// Runs as long as the screen is there, also while the wrist is down. It returns when a last step
    /// that finishes by itself is over.
    func tick() async {
        while !Task.isCancelled {
            now = store.now
            recorder.look()
            feelTheStep()
            if isRunning, isOver {
                ringOnce()
                if session.isLast, step.finishesAutomatically, !advance() { return }
            }
            try? await Task.sleep(for: .milliseconds(200))
        }
    }

    private func ringOnce() {
        guard !hasRung else { return }
        hasRung = true
        // The wait for Next isn't part of the practice. Speaking may take longer.
        if step.finishesAutomatically { quiet.stop(at: now) }
        feel(.success)
    }

    /// Each breath and each line of a guide can be felt with closed eyes.
    private func feelTheStep() {
        guard isRunning, !isOver else { return }
        switch step {
        case .breathe:
            let isIn = Breath(at: session.clock.elapsed(at: now)).isIn
            if let lastBreath, lastBreath != isIn { feel(isIn ? .directionUp : .directionDown) }
            lastBreath = isIn
        case .guided:
            if let lastLine, lastLine != guideLine { feel(.click) }
            lastLine = guideLine
        default: break
        }
    }

    private func feel(_ kind: WKHapticType) { WKInterfaceDevice.current().play(kind) }

    // MARK: Speaking

    /// Keeps what was said as an entry, and gives it to the iPhone.
    func keepRecording() {
        guard let (sound, seconds) = recorder.finish() else { return }
        if step == .prayer { return prayers.finishThanks((sound, seconds)) }
        let isThanks = step == .gratitude
        let entry = OasisCore.Entry(
            kind: isThanks ? .gratitude : .journal, title: isThanks ? OasisCore.Entry.thanks : prompt, text: "", date: store.now,
            recording: Recording(file: "\(UUID().uuidString).m4a", seconds: seconds))
        phone.handOver(entry: entry, sound: sound)
        self.entry = entry
        if !isThanks { store.change { $0.prompt += 1 } }
    }

    // MARK: The app comes and goes

    /// Nothing that was said is lost, and the clock waits.
    private func leave() {
        guard !isAway else { return }
        isAway = true
        now = store.now
        keepRecording()
        quiet.stop(at: now)
        if isRunning, !isOver { session.clock.pause(at: now) }
    }

    func leaveForeground() { if runtime?.isRunning != true { leave() } }

    func enterForeground() {
        runtime?.start()
        guard isAway else { return }
        isAway = false
        now = store.now
        // Steps with a clock wait for a tap. The others go on.
        guard !step.hasClock, step != .breathe else { return }
        if !isRunning { session.clock.start(at: now) }
        if !isOver || !step.finishesAutomatically { quiet.start(at: now) }
    }

    /// Ends it, early or not, and says when it was, for Apple Health.
    func end() -> DateInterval? {
        keepRecording()
        prayers.end()
        quiet.stop(at: store.now)
        runtime?.stop()
        store.saveNow()
        return quiet.toSave
    }
}
