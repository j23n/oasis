import OasisCore
import SwiftUI

/// Scripture, when it reads the plan: a part of a chapter, as long as the step.
struct PlanStep: View {
    /// What is read now, and what is around it.
    struct Reading {
        let plan: Plan
        let now: PlanReading
        /// Nothing at the end of the plan.
        let after: PlanReading?
        /// The reading before, when it was more than a few days ago.
        let before: PlanReading?

        init?(library: Library, minutes: Int, on day: Day, in calendar: Calendar) {
            let next = library.planReadings(2, minutes: minutes)
            guard let plan = library.plan, let now = next.first else { return nil }
            self.plan = plan
            self.now = now
            after = next.dropFirst().first
            before = library.planReadingToRecall(on: day, in: calendar)
        }
    }

    @Environment(OasisStore.self) private var store
    let reading: Reading
    @State private var readsBefore = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let before = reading.before {
                    if readsBefore { page(before) } else { recall(before) }
                }
                page(reading.now)
                ending
            }
            .padding(.horizontal, Theme.margin)
            .padding(.vertical, 18)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func page(_ reading: PlanReading) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(Bible.name(reading.passage)).font(.plain(15, .semibold)).foregroundStyle(Color.goldText)
                Title(reading.title, size: 30).foregroundStyle(Color.forest)
            }
            PassageText(blocks: reading.body, size: store.library.bibleFontSize)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .card()
    }

    private func recall(_ reading: PlanReading) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Last time, in \(Bible.name(reading.passage))").font(.plain(15, .semibold)).foregroundStyle(Color.forest)
            Text(reading.headings.joined(separator: ", ")).font(.plain(15)).fixedSize(horizontal: false, vertical: true)
            LinkButton(title: "Read that first") { withAnimation(.easeInOut(duration: 0.25)) { readsBefore = true } }
        }
        .modifier(Tinted())
    }

    private var ending: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let after = reading.after {
                Text("Next time, \(Bible.name(after.passage))").font(.plain(15, .semibold)).foregroundStyle(Color.forest)
                Text(after.title).font(.plain(15))
            } else {
                Text("This is the end of \(reading.plan.name)").font(.plain(15, .semibold)).foregroundStyle(Color.forest)
                Text("You came all the way here.").font(.plain(15))
            }
        }
        .accessibilityElement(children: .combine)
        .modifier(Tinted())
    }

    private struct Tinted: ViewModifier {
        func body(content: Self.Content) -> some View {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(Color.tint, in: .rect(cornerRadius: Theme.corner))
        }
    }
}

/// A passage to read from top to bottom. Prose flows, and poetry keeps its lines.
struct PassageText: View {
    private enum Part {
        case heading(String), title(String), prose([Verse]), poetry(Verse)
    }

    let blocks: [Chapter.Block]
    let size: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: size * 0.55) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                switch part {
                case .heading(let text):
                    Text(text).font(.plain(15, .semibold)).foregroundStyle(Color.forest).padding(.top, 8).accessibilityAddTraits(.isHeader)
                case .title(let text): Text(text).font(.plain(15)).foregroundStyle(Color.soft)
                case .prose(let verses):
                    Text(words(verses)).lineSpacing(size * 0.32)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(verses.map(\.plain).joined(separator: " "))
                case .poetry(let verse):
                    VerseText(verse: verse, size: size, mark: nil, isPicked: false)
                        .accessibilityElement()
                        .accessibilityLabel(verse.plain)
                }
            }
        }
    }

    private var parts: [Part] {
        var parts: [Part] = []
        for block in blocks {
            switch block {
            case .heading(let text): parts.append(.heading(text))
            case .title(let text): parts.append(.title(text))
            case .verse(let verse):
                if verse.text.contains("\n") {
                    parts.append(.poetry(verse))
                } else if !verse.startsParagraph, case .prose(let verses) = parts.last {
                    parts[parts.count - 1] = .prose(verses + [verse])
                } else {
                    parts.append(.prose([verse]))
                }
            }
        }
        return parts
    }

    private func words(_ verses: [Verse]) -> AttributedString {
        var text = AttributedString()
        for verse in verses {
            if !text.characters.isEmpty { text += AttributedString(" ") }
            if !verse.continues {
                // The word joiner keeps a number on the line of its verse. A thin space alone can end a line.
                var number = AttributedString("\(verse.number)\u{2009}\u{2060}")
                number.font = .plain(13)
                number.foregroundColor = .soft
                number.baselineOffset = size * 0.28
                text += number
            }
            var words = AttributedString(verse.text)
            words.font = .reading(size)
            text += words
        }
        return text
    }
}
