import Foundation
import OasisCore
import Observation
import UIKit

/// A pause, or one practice, from the first step to the last. It keeps the time, the sounds and
/// what is written, and hands everything over at the end.
@Observable
final class RunModel: Identifiable {
    let id = UUID()
    private(set) var session: Session
    private(set) var speaks: Bool
    /// The time of day that gives the color, and the verse.
    let look: TimeOfDay
    /// The day that it started on and counts for, even when the next one begins on the way.
    let day: Day
    let reading: Passage
    /// What Scripture reads instead, when it follows the plan.
    let plan: PlanStep.Reading?
    let guide: Content.Guide
    let learning: VerseRef
    var words: HiddenWords
    /// Said for a moment under the title, such as what a button just did.
    private(set) var note: String?
    /// The person wants to feel each breath. Start and end always vibrate.
    private(set) var breathsVibrate: Bool

    var thanks: OasisCore.Entry
    var journal: OasisCore.Entry
    /// Who to pray for, and what is on the screen.
    private(set) var round = PrayerRound(names: [])
    /// What happened, while someone gives thanks for a prayer.
    var answer = ""
    /// The sun sets after a name, and rises with the next one.
    private(set) var sunIsUp = true
    /// The round is only about one person, from their page.
    let onlyFor: PrayerFor.ID?
    private let asksFirst: Bool
    @ObservationIgnored private var hasEnded = false
    /// Nothing moves on while someone types.
    var isTyping = false

    /// Moves forward a few times a second while a clock runs.
    private(set) var now: Date
    @ObservationIgnored private var quiet = QuietTime()
    @ObservationIgnored private var spokenLine: Int?
    @ObservationIgnored private var hasRung = false
    @ObservationIgnored private let thanksEntry = UUID()
    @ObservationIgnored private let pagesEntry = UUID()

    @ObservationIgnored let store: OasisStore
    @ObservationIgnored private let sound: SoundPlayer
    @ObservationIgnored private let recorder: VoiceRecorder
    @ObservationIgnored private let reminders: Reminders
    @ObservationIgnored private let settings: UserDefaults
    private static let silentBreaths = "silentBreaths"

    init(
        session: Session, speaks: Bool, look: TimeOfDay, learning: VerseRef? = nil, readsPlan: Bool = false,
        onlyFor: PrayerFor.ID? = nil, asksFirst: Bool = false, store: OasisStore, sound: SoundPlayer, recorder: VoiceRecorder,
        reminders: Reminders, settings: UserDefaults
    ) {
        self.session = session
        self.speaks = speaks
        self.look = look
        self.onlyFor = onlyFor
        self.asksFirst = asksFirst
        self.store = store
        self.sound = sound
        self.recorder = recorder
        self.reminders = reminders
        self.settings = settings
        breathsVibrate = !settings.bool(forKey: Self.silentBreaths)
        now = store.now
        day = store.today
        reading = Content.reading(for: look, on: day, in: store.calendar)
        plan = readsPlan
            ? PlanStep.Reading(
                library: store.library, minutes: session.length(of: .scripture) ?? Practice.scripture.defaultMinutes, on: day,
                in: store.calendar) : nil
        guide = Content.guide(for: look)
        journal = OasisCore.Entry(id: pagesEntry, title: Content.prompt(store.library.prompt), text: "", date: store.now)
        thanks = OasisCore.Entry(
            id: thanksEntry, kind: .gratitude, title: OasisCore.Entry.thanks, text: "", date: store.now)
        let verse = learning ?? store.library.dueVerse(on: day) ?? reading.first
        self.learning = verse
        words = HiddenWords(Bible.text(Passage(verse)) ?? "", level: .hints)
    }

    var step: Practice { session.step }
    var title: String { session.time?.title ?? step.title }
    var ambience: Ambience { store.library.ambience }
    var isStarted: Bool { session.clock.isRunning || session.clock.elapsed(at: now) > 0 }
    var isOver: Bool { session.clock.isOver(at: now) }
    /// The step waits for Start.
    var waits: Bool { step.hasClock && !isStarted }
    var next: Practice? { session.isLast ? nil : session.steps[session.index + 1] }
    /// Said when the time of a step is over and it waits for Next.
    var ending: String? {
        guard isOver, let next else { return nil }
        return "Tap Next when you are ready. \(next.title) follows."
    }
    /// The entry that was written on the way, for the mood afterwards.
    var lastEntry: UUID? {
        store.library.entries.first { $0.id == pagesEntry || $0.id == thanksEntry }?.id
    }
    var guideLine: Int { guide.line(at: session.clock.progress(at: now)) }

    // MARK: Moving on

    func begin() {
        now = store.now
        enterStep()
    }

    private func enterStep() {
        spokenLine = nil
        hasRung = false
        note = nil
        if step == .prayer { startRound() }
        if session.clock.isRunning {
            quiet.start(at: now)
            startFeedback()
            if step.hasClock { sound.play(ambience) }
        }
        if speaks, !(step == .guided && isRunning) { speakStep() }
        keepAwake()
    }

    var isRunning: Bool { session.clock.isRunning }

    /// Goes to the next step. After the last one it is false.
    func advance() -> Bool {
        recorder.stop()
        now = store.now
        if session.clock.isRunning, isOver { ringOnce() }
        quiet.stop(at: now)
        sound.stop()
        finishStep()
        guard !session.isLast else {
            if !hasRung { Haptics.end() }
            return false
        }
        session.advance(at: now)
        enterStep()
        return true
    }

    private func finishStep() {
        switch step {
        case .journaling:
            keepWords()
            let isPrompt = journal.title == Content.prompt(store.library.prompt)
            if isPrompt, !journal.isBlank { store.change { $0.prompt += 1 } }
        case .gratitude: keepWords()
        case .scripture:
            if let plan { store.change { $0.read(plan.now.passage, on: day) } }
        case .learn:
            let remembered = words.level == .recall, day = day, calendar = store.calendar
            store.change { $0.practiced(learning, remembered: remembered, on: day, in: calendar) }
        default: break
        }
    }

    /// Ends the check-in, early or not, and says when it was, for Apple Health.
    func end() -> DateInterval? {
        recorder.stop()
        now = store.now
        hasEnded = true
        if case .thanks = round.page { keepThanks() }
        quiet.stop(at: now)
        sound.stop()
        Haptics.stop()
        reminders.cancelBell()
        UIApplication.shared.isIdleTimerDisabled = false
        store.saveNow()
        defer { quiet = QuietTime() }
        return quiet.toSave
    }

    // MARK: Writing

    /// Every letter is kept, so that nothing is lost when a call comes in.
    func keepWords() {
        store.change { library in
            library.keep(thanks)
            library.keep(journal)
        }
    }

    func writeOut(_ words: String, of recording: Recording) {
        thanks.writeOut(words, of: recording)
        journal.writeOut(words, of: recording)
    }

    func anotherJournalPrompt() {
        if journal.fact != nil {
            journal.fact = nil
        } else {
            store.change { $0.prompt += 1 }
        }
        journal.title = Content.prompt(store.library.prompt)
    }

    // MARK: Praying

    /// Dark for closed eyes, paper to read and write.
    var isCalm: Bool {
        guard step == .prayer else { return step.isCalm }
        return switch round.page {
        case .name, .anyoneElse: true
        case .change, .thanks: false
        }
    }

    /// The person on the screen.
    var person: PrayerFor? {
        switch round.page {
        case .name(let id), .change(let id), .thanks(let id): store.library.person(id)
        case .anyoneElse: nil
        }
    }

    /// A round about one person has nobody else to come to.
    var isRoundOver: Bool { step == .prayer && onlyFor != nil && round.page == .anyoneElse }

    private func startRound() {
        let day = day, calendar = store.calendar
        store.change { $0.tidyPrayers(on: day, in: calendar) }
        if let onlyFor {
            round = PrayerRound(names: [onlyFor], asksAbout: asksFirst ? onlyFor : nil)
        } else {
            let library = store.library
            round = PrayerRound(names: library.names(on: day, in: calendar), asksAbout: library.personToAskAbout(on: day))
        }
        if case .change(let id) = round.page, store.library.person(id)?.open?.isWaiting(on: day) == true {
            store.change { $0.askedAbout(id, on: day) }
        }
    }

    /// Lets the sun set, and goes to the next name.
    func finishName(isStill: Bool) async {
        guard case .name(let id) = round.page, sunIsUp else { return }
        let now = store.now
        store.change { $0.prayed(for: id, at: now) }
        if !isStill {
            sunIsUp = false
            try? await Task.sleep(for: .milliseconds(700))
            // The person may have left while the sun was setting.
            if hasEnded { return }
        }
        turn { $0.next() }
        sunIsUp = true
    }

    func somethingChanged() { turn { $0.somethingChanged() } }
    func notNow() { turn { $0.next() } }
    func keepPraying() { turn { $0.keepPraying() } }
    func add(_ person: PrayerFor.ID) { turn { $0.add(person) } }

    func letItRest() {
        guard let person else { return }
        let day = day
        store.change { $0.rest(person.id, on: day) }
        turn { $0.leave() }
    }

    func giveThanks() {
        answer = ""
        turn { $0.giveThanks() }
    }

    func finishThanks() {
        keepThanks()
        turn { $0.leave() }
    }

    private func keepThanks() {
        guard let person else { return }
        let answer = answer, now = store.now, day = day
        store.change { $0.answered(person.id, note: answer, at: now, on: day) }
    }

    private func turn(_ change: (inout PrayerRound) -> Void) {
        let before = round.page
        change(&round)
        if speaks, round.page != before, !isRoundOver { speakStep() }
    }

    // MARK: The clock

    func toggleClock() {
        now = store.now
        if session.clock.isRunning {
            session.clock.pause(at: now)
            quiet.stop(at: now)
            sound.stop()
            Haptics.stop()
        } else {
            session.clock.start(at: now)
            quiet.start(at: now)
            startFeedback()
            if step.hasClock { sound.play(ambience) }
            speakLine()
        }
        keepAwake()
    }

    func change(longer: Bool) { session.change(longer: longer, at: store.now) }

    func choose(_ ambience: Ambience) {
        store.change { $0.ambience = ambience }
        if step.hasClock, session.clock.isRunning, !isOver {
            if ambience == .silent { sound.fadeOut() } else { sound.play(ambience) }
        }
    }

    /// Runs as long as the screen is there. With a sound, also while the phone is locked. It returns
    /// when a final practice that finishes automatically is over.
    func tick() async {
        while !Task.isCancelled {
            now = store.now
            speakLine()
            if session.clock.isRunning, isOver {
                ringOnce()
                if session.isLast, step.finishesAutomatically, !isTyping {
                    if !advance() { return }
                }
            }
            try? await Task.sleep(for: .milliseconds(200))
        }
    }

    func toggleBreaths() {
        breathsVibrate.toggle()
        settings.set(!breathsVibrate, forKey: Self.silentBreaths)
        if !breathsVibrate { Haptics.stop() }
        say(breathsVibrate ? "You will feel each breath." : "Breaths are still. Start and end vibrate.")
    }

    private func startFeedback() {
        if step == .breathe, breathsVibrate {
            Haptics.breath(isIn: Breath(at: session.clock.elapsed(at: now)).isIn)
        } else {
            Haptics.start()
        }
    }

    private func say(_ text: String) {
        note = text
        Task {
            try? await Task.sleep(for: .seconds(4))
            if note == text { note = nil }
        }
    }

    private func ringOnce() {
        guard !hasRung else { return }
        hasRung = true
        // The wait for Next isn't part of the practice. Reading and writing may take longer.
        if step.finishesAutomatically { quiet.stop(at: now) }
        Haptics.end()
        if step.hasClock {
            sound.stop()
            sound.ring()
            reminders.cancelBell()
        }
        keepAwake()
    }

    /// The screen stays on while a step that shows its time runs.
    private func keepAwake() {
        UIApplication.shared.isIdleTimerDisabled = step.keepsAwake && session.clock.isRunning && !isOver
    }

    // MARK: The app comes and goes

    func leaveForeground() {
        now = store.now
        store.saveNow()
        Haptics.stop()
        guard step.hasClock, session.clock.isRunning, !isOver else { return quiet.stop(at: now) }
        // The clock goes on. Without a sound the app sleeps, so iOS rings instead.
        if !sound.isPlaying, let end = session.clock.end(at: now) { reminders.ringBell(at: end, now: now) }
    }

    func enterForeground() {
        reminders.cancelBell()
        let last = now
        now = store.now
        if session.clock.isRunning, isOver, !hasRung {
            hasRung = true
            Haptics.end()
            if step.hasClock {
                quiet.stop(at: max(last, session.clock.ended(by: now)))
                sound.stop()
            }
        }
        if session.clock.isRunning, !isOver || !step.finishesAutomatically {
            quiet.start(at: now)
            if step.hasClock, !isOver { sound.play(ambience) }
        }
        keepAwake()
    }

    // MARK: The voice

    func toggleVoice() {
        speaks.toggle()
        spokenLine = nil
        say(speaks ? "Voice on." : "Voice off.")
        if speaks { step.hasClock && isStarted ? speakLine() : speakStep() } else { sound.stopTalking() }
    }

    private func speakStep() {
        switch step {
        case .breathe: sound.say("Breathe in as the sun rises, and out as it sinks.")
        case .scripture:
            if let now = plan?.now {
                return sound.say("\(Bible.name(now.passage)). \(now.title). \(Bible.text(now.passage) ?? "")")
            }
            sound.say("\(Bible.text(reading) ?? "") \(Bible.name(reading)).")
        case .silence: sound.say("Be still. There is nothing to say, and nothing to solve.")
        case .gratitude: sound.say("What are you thankful for?")
        case .journaling: sound.say(journal.title)
        case .prayer:
            let name = person?.name ?? ""
            switch round.page {
            case .name:
                let ask = person?.open?.ask ?? ""
                sound.say("\(name). Say their name, and ask for \(ask.isEmpty ? "one good thing" : ask).")
            case .change: sound.say("How is \(name) now?")
            case .thanks: sound.say("Thank God for it.")
            case .anyoneElse: sound.say("Anyone else on your mind?")
            }
        case .learn: sound.say("\(words.words.joined(separator: " ")) \(Bible.name(learning)).")
        case .guided: sound.say("\(guide.title). Start when you are ready.")
        }
    }

    private func speakLine() {
        guard speaks, step == .guided, session.clock.isRunning, !isOver, spokenLine != guideLine else { return }
        spokenLine = guideLine
        sound.say(guide.lines[guideLine])
    }
}

extension StepClock {
    /// When the clock ran out, or now if it hasn't.
    func ended(by now: Date) -> Date { now.addingTimeInterval(-max(0, elapsed(at: now) - length)) }
}

private extension Library {
    /// Keeps what was written so far, and drops the entry when it is blank again.
    mutating func keep(_ entry: Entry) {
        entry.isBlank ? delete(entry) : save(entry)
    }
}
