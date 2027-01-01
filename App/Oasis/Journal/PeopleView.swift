import OasisCore
import SwiftUI

/// Who someone prays for, who is at rest, and what there is to be thankful for.
struct PeopleView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @Environment(\.dynamicTypeSize) private var textSize

    private var open: [PrayerFor] { store.library.prayers.filter { $0.open != nil } }
    private var resting: [PrayerFor] { store.library.prayers.filter { $0.open == nil } }

    private struct Thanks: Identifiable {
        let person: PrayerFor
        let prayer: Prayer
        var id: Prayer.ID { prayer.id }
    }

    private var thanks: [Thanks] {
        store.library.prayers
            .flatMap { person in person.past.filter { $0.outcome == .answered }.map { Thanks(person: person, prayer: $0) } }
            .sorted { ($0.prayer.ended?.description ?? "") > ($1.prayer.ended?.description ?? "") }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                prayingFor
                if !resting.isEmpty { atRest }
                if !thanks.isEmpty { thankfulFor }
            }
            .padding(.horizontal, Theme.margin)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .onAppear { app.tidyPrayers() }
    }

    private var prayingFor: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                SmallHeading("Praying for")
                Spacer()
                IconButton(icon: "plus", label: "Add someone", size: 16) { app.sheet = .prayer(.new) }
                    .padding(.trailing, -14)
            }
            if open.isEmpty {
                Explanation("Add the people you’d like to pray for. A pause brings up a few names at a time.").padding(.bottom, 12)
            }
            ForEach(open) { person in
                if person.id != open.first?.id { Rule() }
                if let prayer = person.open {
                    row(person, prayer.ask.isEmpty ? "One good thing" : prayer.ask.sentence, store.label(prayer))
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 6)
        .card()
    }

    private var atRest: some View {
        VStack(alignment: .leading, spacing: 4) {
            SmallHeading("Resting")
            Text("Pray for them again whenever you like.").font(.plain(15)).foregroundStyle(Color.soft)
            Flow(spacing: 8, lineSpacing: 8) {
                ForEach(resting) { person in
                    Button { app.sheet = .person(person.id) } label: {
                        Text(person.name)
                            .font(.plain(16, .medium))
                            .padding(.horizontal, 16)
                            .frame(minHeight: Theme.touch)
                            .background(Color.cream, in: Capsule(style: .circular))
                            .contentShape(.capsule)
                    }
                    .buttonStyle(Pressed())
                }
            }
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .card()
    }

    private var thankfulFor: some View {
        VStack(alignment: .leading, spacing: 0) {
            SmallHeading("Thankful for").padding(.top, 10)
            ForEach(thanks) { item in
                if item.id != thanks.first?.id { Rule() }
                row(
                    item.person, item.prayer.ask.isEmpty ? item.prayer.note ?? "An answered prayer" : item.prayer.ask.sentence,
                    item.prayer.ended.map { store.month(of: $0) } ?? "")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 6)
        .card()
    }

    private func row(_ person: PrayerFor, _ detail: String, _ time: String) -> some View {
        Button { app.sheet = .person(person.id) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(person.name).font(.plain(17, .semibold)).foregroundStyle(Color.forest)
                    Text(detail).font(.plain(15)).foregroundStyle(Color.soft)
                        .lineLimit(textSize.isAccessibilitySize ? nil : 2)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Text(time).font(.plain(14)).foregroundStyle(Color.soft)
            }
            .padding(.vertical, 10)
            .frame(minHeight: 62)
            .contentShape(.rect)
        }
        .buttonStyle(Pressed())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// One person: what is asked for them now, and what was asked before.
struct PersonView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let id: PrayerFor.ID
    @State private var asksToRemove = false

    var body: some View {
        if let person = store.library.person(id) { page(person) }
    }

    private func page(_ person: PrayerFor) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top) {
                        Title(person.name, size: 42).foregroundStyle(Color.forest).padding(.leading, 6)
                        Spacer()
                        RoundButton(icon: "xmark", label: "Close") { dismiss() }
                    }
                    if let prayer = person.open { now(person, prayer) }
                    if !person.past.isEmpty { before(person.past) }
                    HStack {
                        Text("Private to you, and kept on this iPhone.").font(.plain(14)).foregroundStyle(Color.soft)
                        Spacer()
                        IconButton(icon: "trash", label: "Remove \(person.name)") { asksToRemove = true }
                            .foregroundStyle(Color.sageDeep)
                    }
                    .padding(.leading, 6)
                }
                .padding(.horizontal, Theme.margin)
                .padding(.vertical, 20)
            }
            .scrollBounceBehavior(.basedOnSize)
            MainButton(title: person.open == nil ? "Pray for \(person.name) again" : "Pray for \(person.name) now") {
                if person.open == nil { app.sheet = .prayer(.change(id)) } else { app.pray(for: id) }
            }
            .padding(.horizontal, Theme.margin)
            .padding(.vertical, 10)
        }
        .confirmationDialog("Remove \(person.name) and these prayers?", isPresented: $asksToRemove, titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                dismiss()
                store.change { $0.delete(person) }
                store.saveNow()
            }
        } message: {
            Text("What you wrote in your journal stays.")
        }
    }

    private func now(_ person: PrayerFor, _ prayer: Prayer) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("You ask for").font(.plain(15)).foregroundStyle(Color.onForest)
            Title(prayer.ask.isEmpty ? "One good thing" : prayer.ask.sentence, size: 28)
            Flow(spacing: 8, lineSpacing: 8) {
                glass(store.label(prayer).sentence, hint: "Changes what you ask for, and how long") { app.sheet = .prayer(.change(id)) }
                glass("Something changed") { app.pray(for: id, asksFirst: true) }
            }
            .padding(.top, 10)
        }
        .foregroundStyle(Color.cream)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Color.forest, in: .rect(cornerRadius: Theme.corner))
    }

    private func glass(_ title: String, hint: String = "", action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.plain(15, .semibold))
                .padding(.horizontal, 16)
                .frame(minHeight: Theme.touch)
                .background(.white.opacity(0.14), in: Capsule(style: .circular))
                .contentShape(.capsule)
        }
        .buttonStyle(Pressed())
        .accessibilityHint(hint)
    }

    private func before(_ prayers: [Prayer]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SmallHeading("Along the way")
            ForEach(prayers) { prayer in
                if prayer.id != prayers.first?.id { Rule() }
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(prayer.ended.map { store.month(of: $0) } ?? "Earlier")
                        Spacer()
                        if prayer.outcome == .answered { Image(systemName: "checkmark").font(.system(size: 12, weight: .semibold)) }
                        Text(prayer.outcome == .answered ? "answered" : "came to rest")
                    }
                    .font(.plain(14))
                    .foregroundStyle(Color.soft)
                    Text(prayer.ask.isEmpty ? "One good thing" : prayer.ask.sentence).font(.display(22)).foregroundStyle(Color.forest)
                    if let note = prayer.note { Text(note).font(.plain(16)).lineSpacing(3) }
                }
                .padding(.vertical, 14)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .card()
    }
}

/// A name, what to ask for, and how long.
struct PrayerSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let edit: AppModel.PrayerEdit
    @State private var name = ""
    @State private var ask = ""
    @State private var span = Prayer.Span.aWhile
    @State private var until = Date.now
    @FocusState private var isNaming: Bool

    private var isNew: Bool { if case .new = edit { true } else { false } }
    private var shownName: String {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "This name" : name
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .top) {
                        Title(isNew ? "Who is on your mind?" : "What will you ask for?", size: 34).foregroundStyle(Color.forest).padding(.leading, 4)
                        Spacer()
                        RoundButton(icon: "xmark", label: "Close") { dismiss() }
                    }
                    .padding(.bottom, 10)
                    FieldLabel("Name")
                    WordsField(label: "Name", prompt: "Name", text: $name)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .focused($isNaming)
                    FieldLabel("What to ask for", isOptional: true).padding(.top, 12)
                    WordsField(label: "What to ask for", prompt: "One good thing", text: $ask)
                        .textInputAutocapitalization(.never)
                    SmallHeading("How long").padding(.leading, 4).padding(.top, 14)
                    LazyVGrid(columns: [GridItem(spacing: 8), GridItem()], spacing: 8) {
                        ForEach(Prayer.Span.allCases) { item in choice(item) }
                    }
                    if span == .until {
                        DatePicker("The day", selection: $until, in: store.today.date(in: store.calendar)..., displayedComponents: .date)
                            .font(.plain(17))
                            .padding(.horizontal, 4)
                            .padding(.top, 8)
                    }
                    Explanation(explanation).foregroundStyle(Color.soft).padding(.horizontal, 4).padding(.top, 8)
                }
                .padding(20)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            MainButton(title: isNew ? "Add" : "Keep praying", action: save)
                .disabled(name.allSatisfy(\.isWhitespace))
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
        }
        .onAppear(perform: start)
    }

    private func choice(_ item: Prayer.Span) -> some View {
        Button { span = item } label: {
            Text(item.title)
                .font(.plain(16, .semibold))
                .foregroundStyle(item == span ? Color.white : .forest)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(item == span ? Color.sageDeep : .white, in: Capsule(style: .circular))
                .contentShape(.capsule)
        }
        .buttonStyle(Pressed())
        .accessibilityAddTraits(item == span ? .isSelected : [])
    }

    private var explanation: String {
        switch span {
        case .today: "\(shownName) comes up in today’s pauses. Tomorrow the prayer is gone."
        case .aWhile: "After four weeks, Oasis asks once how it is going. If you don’t answer, it comes to rest."
        case .until: "\(shownName) comes up until that day, and then Oasis asks once how it went."
        case .always: "\(shownName) keeps coming round. Oasis never asks about it."
        }
    }

    private func start() {
        let calendar = store.calendar, week = store.today.adding(7, in: calendar)
        until = week.date(in: calendar)
        switch edit {
        case .new: isNaming = true
        case .keep(let id), .change(let id):
            guard let person = store.library.person(id) else { return }
            name = person.name
            guard let prayer = person.open else { return }
            ask = prayer.ask
            // A day that has passed isn't one to pray until.
            if prayer.isActive(on: store.today) {
                span = prayer.span
                if let day = prayer.until, span == .until { until = day.date(in: calendar) }
            }
        }
    }

    private func save() {
        app.save(edit, name: name, ask: ask, span: span, until: Day(until, in: store.calendar))
    }
}

/// A small label over a field.
struct FieldLabel: View {
    let text: String
    let isOptional: Bool

    init(_ text: String, isOptional: Bool = false) {
        self.text = text
        self.isOptional = isOptional
    }

    var body: some View {
        HStack(spacing: 5) {
            Text(text).font(.plain(15, .semibold)).foregroundStyle(Color.forest)
            if isOptional { Text("if you like").font(.plain(15)).foregroundStyle(Color.soft) }
        }
        .padding(.leading, 4)
        .accessibilityHidden(true)
    }
}

/// A field for a few words, which grows with them.
struct WordsField: View {
    let label: String
    let prompt: String
    @Binding var text: String

    var body: some View {
        TextField(label, text: $text, prompt: Text(prompt).foregroundStyle(Color(0x6B6552)), axis: .vertical)
            .font(.plain(17))
            .lineLimit(1...5)
            // With a prompt, the title isn't read aloud.
            .accessibilityLabel(label)
            .submitLabel(.done)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .frame(minHeight: 50)
            .background(.white, in: .rect(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color(0x8A836F)) }
    }
}

extension String {
    /// With a capital at the start, for a line of its own.
    var sentence: String { prefix(1).uppercased() + dropFirst() }
}

extension OasisStore {
    /// "Friday" for a day in the week around today, or "Jun 3".
    func name(of day: Day?) -> String {
        guard let day else { return "The day" }
        let date = day.date(in: calendar), days = day.number(in: calendar) - today.number(in: calendar)
        return abs(days) < 7 ? date.formatted(.dateTime.weekday(.wide)) : date.formatted(.dateTime.month(.abbreviated).day())
    }

    /// "March", or "March 2026" in another year.
    func month(of day: Day) -> String {
        let date = day.date(in: calendar)
        return calendar.isDate(date, equalTo: now, toGranularity: .year)
            ? date.formatted(.dateTime.month(.wide)) : date.formatted(.dateTime.month(.wide).year())
    }

    /// How long a prayer comes up.
    func label(_ prayer: Prayer) -> String {
        if prayer.isWaiting(on: today) { return "how is it now?" }
        return switch prayer.span {
        case .today: "today"
        case .aWhile: "for a while"
        case .until: prayer.until == today ? "until today" : "until \(name(of: prayer.until))"
        case .always: "always"
        }
    }
}
