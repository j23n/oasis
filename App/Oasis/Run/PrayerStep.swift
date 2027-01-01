import OasisCore
import SwiftUI

/// A few people, one at a time. Each name is in the sun, which sets before the next one.
struct PrayerStep: View {
    let model: RunModel
    var isWriting: FocusState<Bool>.Binding
    let add: () -> Void
    let keep: () -> Void

    var body: some View {
        switch model.round.page {
        case .name, .anyoneElse: praying
        case .change(let id): if let person = model.store.library.person(id) { change(person) }
        case .thanks(let id): if let person = model.store.library.person(id) { thanks(person) }
        }
    }

    // MARK: Closed eyes

    private var praying: some View {
        let person = model.person
        return VStack(alignment: .leading, spacing: 0) {
            Group {
                if let person { ask(person) } else { anyoneElse }
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)
            CalmSun(height: person != nil && model.sunIsUp ? 68 : -150, name: person?.name ?? "")
                .animation(.easeInOut(duration: 0.7), value: model.sunIsUp)
                .overlay(alignment: .bottom) { if person != nil { dots } }
        }
    }

    private func ask(_ person: PrayerFor) -> some View {
        let ask = person.open?.ask ?? ""
        return VStack(alignment: .leading, spacing: 6) {
            Text("Say their name, and ask for").font(.plain(17)).foregroundStyle(Color.onForest)
            Title(ask.isEmpty ? "one good thing" : ask, size: 36)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(model.sunIsUp ? 1 : 0)
        .animation(.easeInOut(duration: 0.4), value: model.sunIsUp)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(person.name). Say their name, and ask for \(ask.isEmpty ? "one good thing" : ask)")
        .accessibilityAddTraits(.isHeader)
    }

    private var anyoneElse: some View {
        VStack(alignment: .leading, spacing: 12) {
            Title("Anyone else on your mind?", size: 40)
            Explanation(
                model.store.library.prayers.isEmpty
                    ? "Add a name. A pause brings up a few at a time." : "The others come round in the next pauses.")
                .foregroundStyle(Color.onForest)
            Button(action: add) {
                Label("Add someone", systemImage: "plus")
                    .font(.plain(16, .semibold))
                    .padding(.horizontal, 20)
                    .frame(minHeight: 48)
                    .background(.white.opacity(0.14), in: Capsule(style: .circular))
                    .contentShape(.capsule)
            }
            .buttonStyle(Pressed())
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var dots: some View {
        let count = model.round.names.count, place = model.round.place ?? 0
        if count > 1 {
            HStack(spacing: 10) {
                ForEach(0..<count, id: \.self) { index in
                    Circle().fill(Color.blush.opacity(index <= place ? 1 : 0.32)).frame(width: 8, height: 8)
                }
            }
            // Large enough to find by touch, without moving the dots.
            .padding(.horizontal, 10).padding(.top, 36)
            .contentShape(.accessibility, .rect)
            .accessibilityElement()
            .accessibilityLabel("Name \(place + 1) of \(count)")
            .padding(.horizontal, -10).padding(.top, -36)
        }
    }

    // MARK: How is Ruth now?

    private func change(_ person: PrayerFor) -> some View {
        let prayer = person.open, isOver = prayer?.isWaiting(on: model.day) == true
        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    if isOver, let prayer {
                        Text(prayer.span == .until ? "\(model.store.name(of: prayer.until)) has come and gone" : "Four weeks have gone by")
                            .font(.plain(15, .semibold)).foregroundStyle(Color.goldText)
                    }
                    Title("How is \(person.name) now?", size: 40).foregroundStyle(Color.forest)
                    if let ask = prayer?.ask, !ask.isEmpty { Explanation("You asked for \(ask).") }
                }
                .padding(.horizontal, 8)
                VStack(spacing: 0) {
                    row("checkmark", "It was answered", "Give thanks, and keep it if you like") { model.giveThanks() }
                    Rule()
                    row("arrow.triangle.2.circlepath", "Keep praying", "For the same, or something new", action: keep)
                    Rule()
                    row("moon", "Let it rest", "However it turned out") { model.letItRest() }
                }
                .card()
                if isOver {
                    Text("Oasis asks only once. If you leave it, it comes to rest by itself, and \(person.name) stays among your people.")
                        .font(.plain(15)).lineSpacing(3).foregroundStyle(Color.soft).padding(.horizontal, 8)
                }
            }
            .padding(.horizontal, Theme.margin)
            .padding(.vertical, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func row(_ icon: String, _ title: String, _ hint: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Tile(icon: icon, side: 44)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.plain(17, .semibold)).foregroundStyle(Color.forest)
                    Text(hint).font(.plain(15)).foregroundStyle(Color.soft)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .medium)).foregroundStyle(Color.soft)
            }
            .padding(16)
            .contentShape(.rect)
        }
        .buttonStyle(Pressed())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: Thanks

    private func thanks(_ person: PrayerFor) -> some View {
        @Bindable var model = model
        return ScrollView {
            VStack(spacing: 14) {
                if !isWriting.wrappedValue { ThanksScene(name: person.name).frame(height: 240) }
                VStack(alignment: .leading, spacing: 6) {
                    Title("Thank God for it", size: 30).foregroundStyle(Color.forest)
                    if let ask = person.open?.ask, !ask.isEmpty { Explanation(ask.sentence).foregroundStyle(Color.soft) }
                    FieldLabel("What happened", isOptional: true).padding(.top, 8)
                    WordsField(label: "What happened", prompt: "In your own words", text: $model.answer)
                        .focused(isWriting)
                    Text("Your words are kept in your journal, and with \(person.name).")
                        .font(.plain(15)).foregroundStyle(Color.soft).padding(.top, 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(22)
                .card()
            }
            .padding(.horizontal, Theme.margin)
            .padding(.vertical, 14)
        }
        .scrollBounceBehavior(.basedOnSize)
        .animation(.easeInOut(duration: 0.2), value: isWriting.wrappedValue)
    }
}
