import OasisCore
import SwiftUI

/// A page to write on, and everything that was written.
struct JournalView: View {
    private enum Side: String, CaseIterable, Identifiable {
        case write, entries
        var id: Self { self }
    }

    @Environment(AppModel.self) private var app
    @FocusState private var isWriting: Bool

    var body: some View {
        @Bindable var app = app
        VStack(spacing: 12) {
            if !app.isWriting {
                HStack {
                    Title("Journal").lineLimit(1).foregroundStyle(Color.forest)
                    Spacer(minLength: 12)
                    Segments(
                        label: "View", values: Side.allCases, title: { $0.rawValue.capitalized },
                        choice: Binding { app.isOnWhite ? .write : .entries } set: { app.isOnWhite = $0 == .write })
                        .frame(width: 184)
                }
                .padding(.leading, 22)
                .padding(.trailing, Theme.margin)
                .padding(.top, 6)
            }
            if app.isOnWhite {
                VStack(spacing: 10) {
                    JournalPage(
                        entry: $app.draft, isFocused: $isWriting, changePrompt: another, toggleGratitude: app.toggleGratitude)
                    JournalTools(entry: $app.draft, isFocused: $isWriting, moodPlace: .draft) {
                        Spacer(minLength: 0)
                        MainButton(title: "Save", fills: false, action: save).disabled(app.draft.isBlank)
                    }
                }
                .padding(.bottom, isWriting ? 10 : 0)
                .background { JournalPaper() }
            } else {
                EntriesView()
            }
        }
        .animation(.easeInOut(duration: 0.2), value: app.isWriting)
        .onChange(of: isWriting) { _, focused in app.isWriting = focused }
        .onDisappear { app.isWriting = false }
    }

    private func another() {
        if app.draft.fact != nil { return app.draft.drop(prompt: Content.prompt(app.store.library.prompt)) }
        app.store.change { $0.prompt += 1 }
        if app.store.library.draft != nil { app.draft.title = Content.prompt(app.store.library.prompt) }
    }

    private func save() {
        isWriting = false
        app.saveDraft()
        app.isOnWhite = false
    }
}

/// The white page under what someone writes.
struct JournalPaper: View {
    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28)
            .fill(.white)
            .ignoresSafeArea(.container, edges: .bottom)
            .shadow(color: Color.forest.opacity(0.07), radius: 12, y: -6)
    }
}

extension OasisCore.Entry {
    /// What the page asks. Gratitude is kept under a title of its own.
    var question: String { kind == .gratitude && title == Self.thanks ? "What are you thankful for?" : title }

    /// Makes something from the day the question of this entry.
    mutating func take(_ fact: DayFact) {
        self.fact = fact
        kind = .journal
        title = fact.question
    }

    /// Takes what came from the day out again, and its question with it.
    mutating func drop(prompt: String) {
        fact = nil
        if kind == .journal { title = prompt }
    }
}

/// A question and room to write, which gets all the height that is left.
struct JournalPage: View {
    @Environment(AppModel.self) private var app
    @Binding var entry: OasisCore.Entry
    let isFocused: FocusState<Bool>.Binding
    var changePrompt: (() -> Void)?
    var toggleGratitude: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                Title(entry.question, size: 24)
                    .foregroundStyle(Color.forest)
                    .padding(.top, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let toggleGratitude { gratitude(toggleGratitude) }
                if let changePrompt, entry.kind == .journal {
                    RoundButton(icon: "chevron.right", label: "Another question", look: .flat, action: changePrompt)
                }
            }
            .padding(.leading, 24)
            .padding(.trailing, Theme.margin)
            Editor(label: "Your entry", placeholder: placeholder, text: $entry.text, isFocused: isFocused)
                .padding(.horizontal, 24)
                .frame(minHeight: 60)
            if entry.fact != nil || entry.verse != nil {
                VStack(spacing: 10) {
                    if let fact = entry.fact {
                        attachment(fact.title, fact.kind.icon, "Take it out of this entry") {
                            entry.drop(prompt: Content.prompt(app.store.library.prompt))
                        }
                    }
                    if let verse = entry.verse {
                        attachment(Bible.name(verse), "book.closed", "Remove the verse") { entry.verse = nil }
                    }
                }
                .padding(.horizontal, Theme.margin)
            }
        }
        .padding(.top, 14)
    }

    private var placeholder: String {
        if let recording = entry.recording { return app.writingOut == recording.file ? "Writing it down…" : "Add words if you like" }
        return app.recorder.isRecording ? "" : "Write here, or say it"
    }

    private func gratitude(_ toggle: @escaping () -> Void) -> some View {
        let isOn = entry.kind == .gratitude
        return Button(action: toggle) {
            Image(systemName: Practice.gratitude.icon)
                .font(.system(size: 17))
                .foregroundStyle(isOn ? Color.white : Practice.gratitude.color)
                .frame(width: Theme.touch, height: Theme.touch)
                .background(isOn ? Practice.gratitude.color : .cream, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(Pressed())
        .accessibilityLabel("Gratitude")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func attachment(_ title: String, _ icon: String, _ label: String, remove: @escaping () -> Void) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon).font(.system(size: 16)).foregroundStyle(Color.sageDeep).accessibilityHidden(true)
            Text(title).font(.plain(15))
            Spacer()
            IconButton(icon: "xmark", label: label, size: 13, action: remove).foregroundStyle(Color.soft)
        }
        .padding(.leading, 14)
        .background(Color.cream, in: .rect(cornerRadius: 16))
    }
}

/// Everything that goes with the words, in one slim row: the voice, the mood and the day.
struct JournalTools<Trailing: View>: View {
    @Environment(AppModel.self) private var app
    @Environment(HealthLog.self) private var health
    @Environment(VoiceRecorder.self) private var recorder
    @Environment(VoicePlayer.self) private var player
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @Binding var entry: OasisCore.Entry
    let isFocused: FocusState<Bool>.Binding
    let moodPlace: AppModel.MoodFor
    var offersDay = true
    /// What ends the row, such as Save.
    @ViewBuilder let trailing: Trailing
    @State private var showsDay = false

    private var hasDay: Bool { offersDay && !isFocused.wrappedValue && (app.asksForDay || !health.reading.isEmpty) }

    var body: some View {
        @Bindable var recorder = recorder
        VStack(spacing: 10) {
            if showsDay, hasDay, !recorder.isRecording { day }
            HStack(spacing: 8) { if recorder.isRecording { listening } else { buttons } }
                .frame(minHeight: 54)
                .padding(.horizontal, Theme.margin)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .task(id: phase) { if offersDay, phase == .active { await health.look() } }
        .onAppear { if Demo.showsDay { showsDay = true } }
        .onDisappear {
            recorder.stop()
            player.stop()
        }
        .alert("Oasis can’t hear you", isPresented: $recorder.isDenied) {
            Button("Open settings") { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }
            Button("Not now", role: .cancel) {}
        } message: {
            Text("The microphone is off for Oasis. You can turn it on in iOS’s settings.")
        }
        .alert("That didn’t work", isPresented: $recorder.hasFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("The recording couldn’t be made. Your words are still here.")
        }
    }

    // MARK: The voice

    @ViewBuilder private var listening: some View {
        tool("trash", "Throw this recording away", color: .soft) { recorder.discard() }
        VoiceBars(levels: recorder.levels).frame(height: 40)
        Text(Recording(file: "", seconds: Int(recorder.seconds)).length)
            .font(.plain(15)).monospacedDigit().foregroundStyle(Color.soft)
            .accessibilityLabel("Recording")
        tool("stop.fill", "Stop and keep the recording", color: .forest, fill: .blush) { recorder.stop() }
    }

    @ViewBuilder private var buttons: some View {
        if let recording = entry.recording {
            heard(recording)
        } else {
            tool("mic", "Record a voice message", color: .forest, fill: .blush) {
                isFocused.wrappedValue = false
                app.record { entry.recording = $0 }
            }
        }
        tool("face.smiling", "Mood", value: entry.mood?.title, color: entry.mood == nil ? .sageDeep : .white,
             fill: entry.mood == nil ? .cream : .sageDeep) { app.sheet = .mood(moodPlace) }
        if hasDay {
            tool("sun.max", "From your day", value: showsDay ? "Open" : "Closed", fill: showsDay ? Color(0xDDE3D5) : .cream) {
                withAnimation(.easeInOut(duration: 0.25)) { showsDay.toggle() }
            }
        }
        if isFocused.wrappedValue {
            tool("keyboard.chevron.compact.down", "Close the keyboard", color: .soft) { isFocused.wrappedValue = false }
        }
        trailing
    }

    private func heard(_ recording: Recording) -> some View {
        HStack(spacing: 0) {
            Button { player.toggle(recording) } label: {
                HStack(spacing: 7) {
                    Image(systemName: player.isPlaying(recording) ? "pause.fill" : "play.fill").font(.system(size: 15))
                    Text(player.time(of: recording)).font(.plain(16, .semibold)).monospacedDigit().lineLimit(1).fixedSize()
                }
                .padding(.leading, 14)
                .frame(minHeight: 48)
                .contentShape(.rect)
            }
            .buttonStyle(Pressed())
            .accessibilityLabel(player.isPlaying(recording) ? "Pause" : "Play the recording")
            .accessibilityValue(recording.spokenLength)
            IconButton(icon: "xmark", label: "Delete the recording", size: 13) {
                player.stop()
                entry.recording = nil
            }
        }
        .foregroundStyle(Color.forest)
        .background(Color.blush, in: Capsule(style: .circular))
    }

    private func tool(
        _ icon: String, _ label: String, value: String? = nil, color: Color = .sageDeep, fill: Color = .cream,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundStyle(color)
                .frame(width: 48, height: 48)
                .background(fill, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(Pressed())
        .accessibilityLabel(label)
        .accessibilityValue(value ?? "")
        .accessibilityShowsLargeContentViewer { Label(label, systemImage: icon) }
    }

    // MARK: From your day

    @ViewBuilder private var day: some View {
        if app.asksForDay {
            // Large text scrolls, so that the page keeps its place.
            ViewThatFits(in: .vertical) {
                ask
                ScrollView { ask }
            }
        } else {
            facts
        }
    }

    private var ask: some View {
        VStack(alignment: .leading, spacing: 4) {
            Explanation("A walk or a good night’s sleep can become a question to write about. You choose what Oasis reads from Apple Health.")
            Flow(spacing: 26) {
                LinkButton(title: "Choose what to read") {
                    app.settle(.day)
                    Task { await health.set(Set(DayFact.Kind.allCases)) }
                }
                LinkButton(title: "Not now", color: .soft) { app.settle(.day) }
            }
        }
        .padding(.horizontal, 24)
    }

    private var facts: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(health.facts) { fact in card(fact) }
                Button { app.sheet = .health } label: {
                    VStack(alignment: .leading) {
                        Image(systemName: "heart").font(.system(size: 19))
                        Spacer(minLength: 8)
                        Text(health.facts.isEmpty ? "Nothing yet today. Choose what to read" : "Choose what to read")
                            .font(.plain(15, .semibold)).multilineTextAlignment(.leading)
                    }
                    .foregroundStyle(Color.sageDeep)
                    .padding(14)
                    .frame(width: health.facts.isEmpty ? 210 : 132, alignment: .leading)
                    .frame(minHeight: 96)
                    .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(Color.rule) }
                    .contentShape(.rect)
                }
                .buttonStyle(Pressed())
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Theme.margin)
            .padding(.bottom, 4)
        }
        .scrollIndicators(.hidden)
    }

    private func card(_ fact: DayFact) -> some View {
        let isOn = entry.fact == fact
        return Button {
            if isOn { return entry.drop(prompt: Content.prompt(app.store.library.prompt)) }
            entry.take(fact)
            withAnimation(.easeInOut(duration: 0.25)) { showsDay = false }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Image(systemName: fact.kind.icon).font(.system(size: 18))
                    Spacer()
                    Image(systemName: isOn ? "checkmark" : "plus").font(.system(size: 14, weight: .medium))
                }
                Spacer(minLength: 8)
                Text(fact.title).font(.plain(15, .semibold))
                Text(fact.detail).font(.plain(14))
            }
            .multilineTextAlignment(.leading)
            .foregroundStyle(isOn ? Color.white : .ink)
            .padding(14)
            .frame(width: 154, alignment: .leading)
            .frame(minHeight: 96, maxHeight: .infinity)
            .background(isOn ? Color.sageDeep : .cream, in: .rect(cornerRadius: 20))
            .contentShape(.rect)
        }
        .buttonStyle(Pressed())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint("Asks a question about it")
    }
}

private struct EntriesView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @Environment(VoicePlayer.self) private var player
    @State private var onlyGratitude = Demo.onlyGratitude
    @State private var isAdding = false
    @State private var name = ""

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Pill(title: "All", isOn: !onlyGratitude) { onlyGratitude = false }
                    Pill(title: "Gratitude", icon: Practice.gratitude.icon, isOn: onlyGratitude) { onlyGratitude = true }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Show")
                if !onlyGratitude { prayers }
                if entries.isEmpty {
                    Explanation(onlyGratitude
                        ? "What you are thankful for is kept here." : "What you write or say is kept here, and only on this iPhone.")
                        .padding(6)
                }
                ForEach(entries) { entry in card(entry) }
            }
            .padding(.horizontal, Theme.margin)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .onDisappear { player.stop() }
        .alert("Who are you praying for?", isPresented: $isAdding) {
            TextField("Name", text: $name)
            Button("Add") { store.change { $0.pray(for: name) } }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var entries: [OasisCore.Entry] {
        onlyGratitude ? store.library.entries.filter { $0.kind == .gratitude } : store.library.entries
    }

    /// The recording plays in its place. The rest opens the entry.
    private func card(_ entry: OasisCore.Entry) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { app.sheet = .entry(entry) } label: { row(entry) }.buttonStyle(Pressed())
            if let recording = entry.recording {
                ListenButton(recording: recording).padding(.leading, 20).padding(.top, -4).padding(.bottom, 16)
            }
        }
        .card()
    }

    private func row(_ entry: OasisCore.Entry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(store.label(day: entry.date) + ", " + entry.date.formatted(date: .omitted, time: .shortened))
                    .font(.plain(14)).foregroundStyle(Color.soft)
                Spacer(minLength: 8)
                if let mood = entry.mood { Tag(title: mood.title, isMood: true) }
            }
            .frame(minHeight: 28)
            Text(entry.name).font(.display(23)).foregroundStyle(Color.forest)
            if !entry.text.isEmpty { Text(entry.text).font(.plain(16)).lineSpacing(3).lineLimit(2) }
            if let fact = entry.fact {
                Label(fact.title, systemImage: fact.kind.icon).font(.plain(14)).foregroundStyle(Color.sageDeep)
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .contentShape(.rect)
    }

    private var prayers: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                SmallHeading("Praying for")
                Spacer()
                IconButton(icon: "plus", label: "Add a name", size: 16) {
                    name = ""
                    isAdding = true
                }
                .padding(.trailing, -10)
            }
            Flow(spacing: 8, lineSpacing: 8) {
                ForEach(store.library.prayers) { prayer in
                    Button { store.change { $0.toggleAnswered(prayer) } } label: {
                        HStack(spacing: 6) {
                            if prayer.answered { Image(systemName: "checkmark").font(.system(size: 12, weight: .semibold)) }
                            Text(prayer.name).font(.plain(16, .medium))
                        }
                        .foregroundStyle(prayer.answered ? Color.sageDeep : .ink)
                        .padding(.horizontal, 16)
                        .frame(minHeight: Theme.touch)
                        .background(prayer.answered ? Color.tint : .cream, in: Capsule(style: .circular))
                        .contentShape(.capsule)
                    }
                    .buttonStyle(Pressed())
                    .accessibilityValue(prayer.answered ? "Answered" : "")
                    .contextMenu { Button("Remove", systemImage: "trash", role: .destructive) { store.change { $0.delete(prayer) } } }
                    .accessibilityAction(named: "Remove") { store.change { $0.delete(prayer) } }
                }
            }
            Text(store.library.prayers.isEmpty ? "Add the people you’d like to pray for." : "Tap a name when a prayer is answered.")
                .font(.plain(14)).foregroundStyle(Color.soft).padding(.top, 6)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 16)
        .card()
    }
}
