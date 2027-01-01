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
                JournalWriter(
                    entry: $app.draft, isFocused: $isWriting, moodPlace: .draft,
                    changePrompt: another, removeFact: dropFact, saveIsFilled: true, save: save)
            } else {
                EntriesView()
            }
        }
        .animation(.easeInOut(duration: 0.2), value: app.isWriting)
        .onChange(of: isWriting) { _, focused in app.isWriting = focused }
        .onDisappear { app.isWriting = false }
    }

    private func another() {
        if app.draft.fact != nil { return dropFact() }
        app.store.change { $0.prompt += 1 }
        if app.store.library.draft != nil { app.draft.title = Content.prompt(app.store.library.prompt) }
    }

    private func dropFact() {
        app.draft.fact = nil
        app.draft.title = Content.prompt(app.store.library.prompt)
    }

    private func save() {
        isWriting = false
        app.saveDraft()
        app.isOnWhite = false
    }
}

/// The question and room to write come first. The day from Apple Health folds away under it.
struct JournalWriter: View {
    @Environment(AppModel.self) private var app
    @Environment(HealthLog.self) private var health
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var entry: OasisCore.Entry
    let isFocused: FocusState<Bool>.Binding
    let moodPlace: AppModel.MoodFor
    let changePrompt: () -> Void
    let removeFact: () -> Void
    let saveIsFilled: Bool
    let save: () -> Void
    @State private var showsDay = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                Title(entry.title, size: 27).foregroundStyle(Color.forest).frame(maxWidth: .infinity, alignment: .leading)
                RoundButton(icon: "chevron.right", label: "Another question", look: .flat, action: changePrompt)
            }
            .padding(.leading, 24)
            .padding(.trailing, Theme.margin)
            Editor(label: "Your entry", text: $entry.text, isFocused: isFocused)
                .padding(.horizontal, 24)
                .frame(minHeight: 60)
            VStack(spacing: 10) {
                if let fact = entry.fact {
                    attachment(fact.title, fact.kind.icon, "Take it out of this entry", remove: removeFact)
                }
                if let verse = entry.verse {
                    attachment(Bible.name(verse), "book.closed", "Remove the verse") { entry.verse = nil }
                }
                dock
            }
            .padding(.horizontal, Theme.margin)
            if !isFocused.wrappedValue, app.asksForDay || !health.reading.isEmpty { day }
        }
        .padding(.top, 20)
        .padding(.bottom, isFocused.wrappedValue ? 10 : 0)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28)
                .fill(.white)
                .ignoresSafeArea(.container, edges: .bottom)
                .shadow(color: Color.forest.opacity(0.07), radius: 12, y: -6)
        }
        .task(id: phase) { if phase == .active { await health.look() } }
        .onAppear { if Demo.showsDay { showsDay = true } }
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

    private var dock: some View {
        HStack(spacing: 10) {
            Button { app.sheet = .mood(moodPlace) } label: {
                HStack(spacing: 8) {
                    Image(systemName: "face.smiling").font(.system(size: 18))
                    Text(entry.mood?.title ?? "Mood").font(.plain(16, .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                }
                .foregroundStyle(Color.sageDeep)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                .background(Color.cream, in: Capsule(style: .circular))
                .contentShape(.capsule)
            }
            .buttonStyle(Pressed())
            .accessibilityLabel(entry.mood.map { "Mood, \($0.title)" } ?? "Mood")
            if isFocused.wrappedValue {
                RoundButton(icon: "keyboard.chevron.compact.down", label: "Close the keyboard", look: .flat) {
                    isFocused.wrappedValue = false
                }
            }
            saveButton
        }
    }

    @ViewBuilder private var saveButton: some View {
        if saveIsFilled {
            MainButton(title: "Save", fills: false, action: save)
                .disabled(entry.isBlank)
        } else {
            LinkButton(title: "Save", action: save)
                .disabled(entry.isBlank)
        }
    }

    // MARK: From your day

    private var day: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rule()
            Button { withAnimation(.easeInOut(duration: 0.25)) { showsDay.toggle() } } label: {
                HStack(spacing: 8) {
                    Text("From your day").font(.plain(15, .semibold)).lineLimit(1).foregroundStyle(Color.forest)
                    if !health.facts.isEmpty, !app.asksForDay, !typeSize.isAccessibilitySize {
                        Text("\(health.facts.count) to write about").font(.plain(15)).lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: showsDay ? "chevron.down" : "chevron.up").font(.system(size: 14, weight: .medium))
                }
                .foregroundStyle(Color.soft)
                .padding(.horizontal, 24)
                .frame(minHeight: 48)
                .contentShape(.rect)
            }
            .buttonStyle(Pressed())
            .accessibilityValue(showsDay ? "Open" : "Closed")
            if showsDay {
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
            if isOn { return removeFact() }
            entry.fact = fact
            entry.title = fact.question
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
    @State private var isAdding = false
    @State private var name = ""

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                prayers
                if store.library.entries.isEmpty {
                    Explanation("What you write is kept here, and only on this iPhone.").padding(6)
                }
                ForEach(store.library.entries) { entry in
                    Button { app.sheet = .entry(entry) } label: { row(entry) }.buttonStyle(Pressed())
                }
            }
            .padding(.horizontal, Theme.margin)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .alert("Who are you praying for?", isPresented: $isAdding) {
            TextField("Name", text: $name)
            Button("Add") { store.change { $0.pray(for: name) } }
            Button("Cancel", role: .cancel) {}
        }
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
            if let recording = entry.recording {
                Label("Voice recording, \(recording.length)", systemImage: "waveform").font(.plain(14)).foregroundStyle(Color.sageDeep)
            }
            if let fact = entry.fact {
                Label(fact.title, systemImage: fact.kind.icon).font(.plain(14)).foregroundStyle(Color.sageDeep)
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .contentShape(.rect)
        .card()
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
